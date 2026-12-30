# Переход с официального Chatwoot 4.20.3 на CoolMan 4.20.3 v1

Руководство рассчитано на действующий **Chatwoot 4.20.3** с Docker Compose v2. Меняются только образы Rails и Sidekiq. Сохраняются имя проекта Compose, PostgreSQL, Redis, файлы, настройки, ключи шифрования и адреса интеграций. Приложение требует четырёх миграций. Новых сервисов нет.

**Сначала отрепетируйте обновление и откат на копии.** Для Community Edition доступна [отдельная инструкция для пробного запуска на Debian](debian-trial.ru.md). Для стенда нужны отдельные PostgreSQL, Redis, файлы и адрес. Заблокируйте исходящий доступ к рабочим провайдерам, SMTP, IMAP, вебхукам и телефонии. Не запускайте реальные задания из копии Redis на стенде с внешним доступом. Выделите окно обслуживания и назначьте ответственного за откат.

| Этап | Условие перехода к следующему этапу |
|---|---|
| Инвентаризация | Подтверждены версия, редакция, имя проекта, фактическая БД и все тома, источники секретов и внешние зависимости. |
| Резервирование | Есть согласованные копии БД, файлов, Redis и конфигурации. Тестовое восстановление прошло. Доступен старый образ. |
| Миграция | Применились ожидаемые четыре миграции. Контрольные количества совпали. |
| Возврат трафика | Подтверждены вход, просмотр старых диалогов и вложений, работа очередей, каналов и интеграций. |

## 1. Проверить действующую установку

Ниже приведены команды Bash для стандартных сервисов `rails`, `sidekiq`, `postgres` и `redis`. Запускайте их в одной сессии из каталога действующего Compose-проекта. Укажите свой файл. Перенесите в массив `COMPOSE` все исходные параметры `-p`, `-f`, `--project-directory` и `--env-file`. При другом имени проекта Compose может подключить пустые тома. Для внешних БД, Redis и файлов используйте соответствующие альтернативы ниже.

```bash
set -euo pipefail
umask 077
BASE_FILE=docker-compose.production.yaml
test -f "$BASE_FILE"
COMPOSE=(docker compose -f "$BASE_FILE")
cw() { "${COMPOSE[@]}" "$@"; }
cw ps
WEB=$(cw ps -q rails)
WORKER=$(cw ps -q sidekiq)
test -n "$WEB"
test -n "$WORKER"
test "$(cw exec -T rails cat /app/VERSION_CW)" = 4.20.3
cw exec -T rails sh -c 'printf "Edition %s, storage %s\n" "${CW_EDITION:-unknown}" "${ACTIVE_STORAGE_SERVICE:-local}"'
docker inspect --format '{{.Config.Image}} {{.Image}}' "$WEB" "$WORKER"
docker inspect --format '{{range .Mounts}}{{println .Destination .Type .Name .Source}}{{end}}' "$WEB" "$WORKER"
cw exec -T rails bundle exec rails db:abort_if_pending_migrations
cw exec -T rails bundle exec rails runner 'puts ActiveRecord::Base.connection.current_database'
```

Сверьте редакцию по образу и условиям лицензии. Последняя команда показывает фактическую БД приложения. `POSTGRES_DB` у контейнера базы может отличаться. Учтите приоритет `DATABASE_URL`. При нескольких экземплярах повторите проверки на всех узлах. Если нет ожидаемых контейнеров, обнаружены старые миграции или версия отличается, разберитесь с расхождениями до переключения.

## 2. Собрать проверенный образ

Используйте чистую копию репозитория на доверенном хосте. Установите `RELEASE_SHA` в полный SHA проверенного коммита из PR и `EDITION` в `ce` или `ee` в соответствии с текущей установкой. Для Enterprise требуется действующая лицензия. Смену редакции, обновление PostgreSQL и смену хранилища планируйте отдельно.

```bash
: "${RELEASE_SHA:?Укажите SHA коммита релиза}"
: "${EDITION:?Укажите ce или ee}"
[[ "$RELEASE_SHA" =~ ^[0-9a-f]{40}$ ]]
[[ "$EDITION" = ce || "$EDITION" = ee ]]
SRC=$(mktemp -d)
git clone --single-branch --branch release/coolman-4.20.3-v1 \
  https://github.com/coolmanfn/coolman-chatwoot.git "$SRC"
git -C "$SRC" merge-base --is-ancestor "$RELEASE_SHA" HEAD
git -C "$SRC" checkout --detach "$RELEASE_SHA"
test "$(cat "$SRC/VERSION_CW")" = 4.20.3
test -z "$(git -C "$SRC" status --porcelain)"
if [[ "$EDITION" = ce ]]; then
  printf '\nenterprise\nspec/enterprise\n' >> "$SRC/.dockerignore"
fi
printf '\nENV CW_EDITION="%s"\n' "$EDITION" >> "$SRC/docker/Dockerfile"
IMAGE="coolman-chatwoot:4.20.3-v1-${EDITION}-${RELEASE_SHA:0:12}"
docker build -f "$SRC/docker/Dockerfile" -t "$IMAGE" "$SRC"
test "$(docker run --rm --network none --entrypoint cat "$IMAGE" /app/.git_sha)" = "$RELEASE_SHA"
docker run --rm --network none --entrypoint sh "$IMAGE" -ec \
  'test "$(cat /app/VERSION_CW)" = 4.20.3
   if [ "$CW_EDITION" = ce ]; then test ! -d /app/enterprise; else test -d /app/enterprise; fi'
```

Штатный Dockerfile использует Git для записи `.git_sha`. Не помещайте в каталог сборки рабочий `.env`, токены, логи или бэкапы. Тег создаётся локально. Для нескольких хостов перенесите тот же образ через закрытый реестр по digest либо через `docker image save` и `docker image load`. Сверьте ID на каждом узле.

## 3. Зафиксировать исходное состояние

Задайте `BACKUP_ROOT` как абсолютный путь к защищённому зашифрованному диску вне репозитория и `CW_DB` как проверенное имя БД. Проверьте свободное место. Если исходные образы веб-приложения и worker различаются, сохраните оба и укажите каждый в своей секции файла отката.

```bash
: "${BACKUP_ROOT:?Укажите защищённый каталог}"
: "${CW_DB:?Укажите фактическое имя БД}"
[[ "$BACKUP_ROOT" = /* ]]
STAMP=$(date -u +%Y%m%dT%H%M%SZ)
BACKUP="$BACKUP_ROOT/coolman-$STAMP"
mkdir -m 700 "$BACKUP"
OLD_ID=$(docker inspect -f '{{.Image}}' "$WEB")
test "$OLD_ID" = "$(docker inspect -f '{{.Image}}' "$WORKER")"
OLD_IMAGE="coolman-chatwoot:rollback-$STAMP"
docker image tag "$OLD_ID" "$OLD_IMAGE"
docker image save -o "$BACKUP/official-image.tar" "$OLD_IMAGE"
printf '%s\n' "$OLD_ID" "$OLD_IMAGE" "$IMAGE" "$RELEASE_SHA" > "$BACKUP/images.txt"
cp -p "$BASE_FILE" "$BACKUP/compose.before.yaml"
cp -p .env "$BACKUP/runtime.env"
cw ps -a > "$BACKUP/services.txt"
```

Исправьте путь к `.env` при другой схеме хранения. Отдельно сохраните все дополнительные файлы Compose, версии Docker secrets и секретов из внешнего хранилища, ключи Rails credentials, привязки томов, настройки прокси и TLS. Не публикуйте `docker compose config`, полный вывод `inspect`, логи с токенами или содержимое бэкапа.

- Сохраните `SECRET_KEY_BASE`, `ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY`, `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY` и `ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT`. Их замена может лишить доступа к зашифрованным данным.
- Сохраните `FRONTEND_URL`, параметры подключения PostgreSQL и Redis, Active Storage, бакета и KMS, OAuth, SSO, SMTP, IMAP, каналов, ботов, API и обратных вызовов. Не заменяйте действующий файл шаблоном репозитория.
- Запишите источники входящих событий, смещения и правила повторов. На время окна обслуживания обеспечьте буферизацию или подтверждённую повторную доставку. Один экран обслуживания не сохраняет входящие запросы.

Подготовьте два файла переопределения рядом с конфигурацией вне публичного Git. Они меняют только образы приложения и политику загрузки. Проверяйте состав сервисов и реальные тома до запуска.

```bash
NEW_FILE="$PWD/compose.coolman-$STAMP.yaml"
OLD_FILE="$PWD/compose.rollback-$STAMP.yaml"
write_images() {
  printf 'services:\n  rails:\n    image: %s\n    pull_policy: never\n  sidekiq:\n    image: %s\n    pull_policy: never\n' "$1" "$1" > "$2"
}
write_images "$IMAGE" "$NEW_FILE"
write_images "$OLD_IMAGE" "$OLD_FILE"
cp -p "$NEW_FILE" "$OLD_FILE" "$BACKUP/"
next_cw() { "${COMPOSE[@]}" -f "$NEW_FILE" "$@"; }
old_cw() { "${COMPOSE[@]}" -f "$OLD_FILE" "$@"; }
next_cw config --quiet
old_cw config --quiet
next_cw config --images
```

## 4. Остановить запись и создать согласованную копию

1. Закройте доступ пользователей и входящие вебхуки на прокси с предусмотренной буферизацией. Приостановите внешние источники записи и планировщики. Не меняйте настройки интеграций и Brand Manager.
2. Переведите Sidekiq в тихий режим. Проверьте в панели Sidekiq, что активные задания завершились. Сохраните размеры очередей, отложенных заданий и повторов. Не очищайте очереди.
3. Остановите все экземпляры приложения. Оставьте PostgreSQL запущенной. Убедитесь, что нет других писателей.

```bash
cw kill -s TSTP sidekiq
# После завершения активных заданий
cw stop -t 120 rails sidekiq
cw ps -a
```

### PostgreSQL

Для стандартной внутренней БД используйте клиент из её контейнера. Для управляемой БД подготовьте точку восстановления провайдера и эквивалентный `pg_dump` с доступом к нужной БД. Сохраните роли, права, расширения и параметры подключения отдельно. Не помещайте пароли в командную строку. Дамп ниже восстанавливается от имени выбранного владельца.

```bash
pg_tool() {
  cw exec -T postgres sh -ec 'tool=$1; shift; exec "$tool" -U "$POSTGRES_USER" "$@"' sh "$@"
}
test "$(pg_tool psql -X -At -d "$CW_DB" -c 'SELECT current_database()')" = "$CW_DB"
test "$(pg_tool psql -X -At -d "$CW_DB" -c 'SELECT count(*) FROM ar_internal_metadata')" -gt 0
cat > "$BACKUP/counts.sql" <<'SQL'
SELECT 'accounts', count(*) FROM accounts
UNION ALL SELECT 'users', count(*) FROM users
UNION ALL SELECT 'account_users', count(*) FROM account_users
UNION ALL SELECT 'inboxes', count(*) FROM inboxes
UNION ALL SELECT 'contacts', count(*) FROM contacts
UNION ALL SELECT 'conversations', count(*) FROM conversations
UNION ALL SELECT 'messages', count(*) FROM messages
UNION ALL SELECT 'attachments', count(*) FROM attachments
UNION ALL SELECT 'active_storage_blobs', count(*) FROM active_storage_blobs
UNION ALL SELECT 'active_storage_attachments', count(*) FROM active_storage_attachments
UNION ALL SELECT 'custom_filters', count(*) FROM custom_filters
UNION ALL SELECT 'webhooks', count(*) FROM webhooks
UNION ALL SELECT 'integrations_hooks', count(*) FROM integrations_hooks
UNION ALL SELECT 'access_tokens', count(*) FROM access_tokens
ORDER BY 1;
SQL
counts() { pg_tool psql -X -v ON_ERROR_STOP=1 -At -d "$1" < "$BACKUP/counts.sql"; }
counts "$CW_DB" > "$BACKUP/before.txt"
pg_tool pg_dump -Fc --no-owner --no-privileges -d "$CW_DB" > "$BACKUP/chatwoot.dump"
test -s "$BACKUP/chatwoot.dump"
cw exec -T postgres pg_restore --list < "$BACKUP/chatwoot.dump" > "$BACKUP/dump.list"
```

Сверьте агрегаты с известной установкой и убедитесь, что в дампе присутствуют сообщения и диалоги. Подсчёты на больших БД могут занять время. Файл списка проверяет только структуру архива. Реальное восстановление обязательно.

### Вложения

Для локального `/app/storage` проверьте, что каталог является постоянным томом или bind mount. Из остановленного контейнера Rails прочитайте его с доступом только для чтения. При другом пути скорректируйте команду. Если файлами пользовались несколько сервисов, проверьте единый источник.

```bash
docker run --rm --network none --volumes-from "$WEB:ro" --entrypoint tar \
  "$OLD_IMAGE" -C /app/storage -cpf - . > "$BACKUP/storage.tar"
tar -tf "$BACKUP/storage.tar" > "$BACKUP/storage.list"
```

Для S3 и совместимых сервисов сделайте независимую резервную копию бакета или префикса на тот же момент. Сохраните версии объектов, права, регион, endpoint, доступ к ключам KMS и проверенный способ возврата. Проверьте несколько реальных ключей из `active_storage_blobs` и размеры объектов. Если использовалось несколько хранилищ, скопируйте каждое. Дамп PostgreSQL содержит ссылки на вложения, их содержимое требует отдельного резервирования.

### Redis и очереди

Для выделенного контейнера Redis со стандартным томом `/data` выполните сохранение и скопируйте весь каталог, включая возможный AOF. Команда `SAVE` блокирует Redis и допустима в согласованное окно только на выделенном экземпляре. Не останавливайте общий Redis. Для внешнего или общего хранилища используйте согласованный снимок провайдера и восстановление в отдельный экземпляр. Зафиксируйте используемые логические БД и настройки Sentinel или TLS.

```bash
REDIS_CID=$(cw ps -q redis)
test -n "$REDIS_CID"
redis_command() {
  cw exec -T redis sh -ec 'export REDISCLI_AUTH="$REDIS_PASSWORD"; exec redis-cli "$@"' sh "$@"
}
test "$(redis_command SAVE)" = OK
cw stop -t 90 redis
docker run --rm --network none --volumes-from "$REDIS_CID:ro" --entrypoint tar \
  "$OLD_IMAGE" -C /data -cpf - . > "$BACKUP/redis.tar"
tar -tf "$BACKUP/redis.tar" > "$BACKUP/redis.list"
cw start redis
test "$(redis_command PING)" = PONG
```

При первой проверке `PING` во время загрузки дождитесь готовности. Проверьте содержимое копий и перенесите их на отдельное защищённое хранилище. На Linux проверяйте контрольные суммы из каталога резервирования.

```bash
(
  cd "$BACKUP"
  find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
  sha256sum --check SHA256SUMS
)
```

### Контрольное восстановление

На изолированном сервере PostgreSQL соответствующей версии с pgvector создайте **новую пустую** БД. Укажите `PGHOST`, `PGPORT`, `PGUSER` для стенда, настройте доступ через менеджер секретов или `.pgpass`. Подключение должно позволять создать необходимые расширения. Команды используют хостовые утилиты PostgreSQL. Не указывайте адрес рабочей базы.

```bash
: "${PGHOST:?Укажите изолированный PostgreSQL}"
: "${PGUSER:?Укажите роль для восстановления на стенде}"
CHECK_DB="cw_check_$STAMP"
createdb --template=template0 "$CHECK_DB"
pg_restore --exit-on-error --no-owner --no-privileges \
  --dbname="$CHECK_DB" "$BACKUP/chatwoot.dump"
psql -X -v ON_ERROR_STOP=1 -At -d "$CHECK_DB" < "$BACKUP/counts.sql" > "$BACKUP/restored.txt"
diff -u "$BACKUP/before.txt" "$BACKUP/restored.txt"
```

Если стенд использует отдельную роль приложения, верните её права и проверьте вход с ней. Распакуйте копии файлов и Redis на стенде в отдельные пустые тома по шагу 7. Проверьте открытие вложений и наличие очередей. Не продолжайте при ошибках копирования или несовпадении данных.

## 5. Применить миграции и проверить приложение

Вернитесь к сессии действующего Compose-проекта. Сохраняйте обслуживание и приостановку входящих событий. До изменений проверьте, что кандидат видит прежнюю версию установленных миграций и ту же БД. Все команды с `--entrypoint bundle` обходят штатный запуск веб-сервера.

```bash
next_cw run --rm --no-deps -e EXPECTED_DB="$CW_DB" --entrypoint bundle rails exec rails runner \
  'db = ActiveRecord::Base.connection; abort "Wrong DB" unless db.current_database == ENV.fetch("EXPECTED_DB") && db.table_exists?(:ar_internal_metadata) && db.table_exists?(:conversations)'
next_cw run --rm --no-deps --entrypoint bundle rails exec rails db:migrate:status
```

На исходной версии должны ожидать только `20261229201723`, `20261229201732`, `20261230002128` и `20261230005352`. Они добавляют права папок, настройки подписей, записи вызовов и историю привязок АТС. При ином списке остановитесь. Не используйте `db:reset`, `db:setup`, `db:seed`, `db:schema:load` или `docker compose down -v`. Для существующей БД используйте обычную миграцию один раз.

```bash
next_cw run --rm --no-deps --entrypoint bundle rails exec rails db:migrate
next_cw run --rm --no-deps --entrypoint bundle rails exec rails db:abort_if_pending_migrations
counts "$CW_DB" > "$BACKUP/after.txt"
diff -u "$BACKUP/before.txt" "$BACKUP/after.txt"
next_cw up -d --no-deps --no-build --pull never --force-recreate rails
test "$(docker inspect -f '{{.Image}}' "$(next_cw ps -q rails)")" = "$(docker image inspect -f '{{.Id}}' "$IMAGE")"
next_cw exec -T rails cat /app/.git_sha
curl --fail --silent --show-error --retry 12 --retry-connrefused --retry-delay 5 \
  http://127.0.0.1:3000/health
```

Для внешней БД выполните тот же SQL через свой клиент. Скорректируйте локальный порт при другом пробросе. `/health` подтверждает запуск Rails. Доступность БД, очередей и вложений проверьте отдельно.

Пока трафик закрыт, войдите как администратор и как агент. Сравните несколько старых тикетов, их ID, историю сообщений, метки, ответственных и вложения разного возраста. Проверьте вход с MFA или SSO, текущие каналы, параметры интеграций и доступность старых настроек. Убедитесь, что существующие папки остались личными, а подписи по умолчанию сохранились.

## 6. Вернуть трафик

**Запуск Sidekiq может инициировать реальные внешние действия.** Перед ним примите решение о продолжении. После первой новой записи или отправки действуют правила отката с сохранением новых данных.

```bash
next_cw up -d --no-deps --no-build --pull never --force-recreate sidekiq
test "$(docker inspect -f '{{.Image}}' "$(next_cw ps -q sidekiq)")" = "$(docker image inspect -f '{{.Id}}' "$IMAGE")"
next_cw ps
next_cw logs --tail 60 rails sidekiq
```

Проверьте обработку очередей, число ошибок и повторов. Откройте доступ постепенно, возобновите приём событий и проверьте дубликаты. По согласованному тестовому каналу проверьте получение и отправку, вебхуки, виджет, почту и загрузку вложений. Проверьте отчёт за период, подпись в редакторе и самоназначение доступного тикета из общей папки. Сохраните новый список Compose-файлов для последующих перезапусков. Не возвращайте `latest` и не удаляйте резервные копии до завершения наблюдения.

## 7. Откат

### Быстрый возврат образа с сохранением текущих данных

Если причина в приложении и БД исправна, закройте трафик, снова остановите источники записи, дождитесь завершения активных задач и сохраните отдельный снимок текущего состояния. Используйте прежний образ и те же тома. Если образ пропал с хоста, загрузите его командой `docker image load -i "$BACKUP/official-image.tar"` и сверьте ID с `images.txt`.

Четыре миграции добавляют столбцы и таблицы. Проверьте совместимость прежнего приложения с этой схемой на стенде. Не выполняйте автоматический `db:rollback`. Удаление новых таблиц уничтожит статистику и права папок, а миграция истории защищает периоды владения от небезопасного отката. При частичной миграции или повреждении данных переходите к восстановлению копий.

```bash
# Если Sidekiq уже остановлен, пропустите отправку сигнала.
if test -n "$(next_cw ps -q sidekiq)"; then
  next_cw kill -s TSTP sidekiq
fi
# Дождитесь окончания активных задач.
next_cw stop -t 120 rails sidekiq
old_cw up -d --no-deps --no-build --pull never --force-recreate rails
test "$(docker inspect -f '{{.Image}}' "$(old_cw ps -q rails)")" = "$OLD_ID"
curl --fail --retry 12 --retry-connrefused --retry-delay 5 http://127.0.0.1:3000/health
```

Повторите проверку входа, диалогов и вложений. Если данные в порядке, поднимите прежний worker командой `old_cw up -d --no-deps --no-build --pull never --force-recreate sidekiq`. Закрепите файл отката в обычном запуске Compose, затем верните трафик. Новые настройки CoolMan останутся в БД до повторного перехода.

### Восстановление в отдельную БД и новые тома

Если после резервирования поступили записи, прямой возврат к старому дампу приведёт к их потере. **Не переключайтесь на старую копию без сверки изменений.** Сохраните обе версии данных и журналы провайдеров. Согласуйте восстановление на нужный момент времени с администратором БД и перенос более поздних сообщений, файлов, изменений статусов и заданий. Повторная доставка уже выполненных заданий может дублировать письма и вебхуки.

1. При закрытом трафике проверьте `sha256sum --check SHA256SUMS` из каталога резервирования. Не перезаписывайте рабочие БД и тома.
2. На выбранном сервере восстановления выполните `createdb`, `pg_restore` и сравнение количеств из шага 4 с новым именем, например `cw_restore_$STAMP`. Подготовьте роли, расширения и доступ приложения. Для управляемых ресурсов восстановите снимки в новые экземпляры.
3. Для локальных хранилищ создайте **новые пустые** тома. Следующий пример использует ранее сохранённый образ как источник утилиты `tar`. Запускайте его на хосте восстановления. Если используется S3, восстановите нужную версию объектов и проверьте доступ к ключам шифрования. При внешнем Redis не выполняйте команды с томом Redis.

```bash
restore_volume() {
  local volume="$1" target="$2" archive="$3"
  test -s "$archive"
  if docker volume inspect "$volume" >/dev/null 2>&1; then
    printf 'Volume already exists: %s\n' "$volume" >&2
    return 1
  fi
  docker volume create "$volume"
  docker run --rm -i --network none -v "$volume:$target" --entrypoint tar \
    "$OLD_IMAGE" -C "$target" -xpf - < "$archive"
}
restore_volume "cw_files_$STAMP" /app/storage "$BACKUP/storage.tar"
restore_volume "cw_queue_$STAMP" /data "$BACKUP/redis.tar"
```

4. В защищённой копии исходной конфигурации задайте восстановленную БД через фактически используемые `DATABASE_URL` или `POSTGRES_DATABASE`, сверив их приоритет. Обновите адреса внешних сервисов при необходимости. Верните исходные секреты. Убедитесь, что имена томов для двух сервисов приложения и Redis совпадают с созданными томами. Для стандартных локальных томов используйте такой дополнительный файл.

```bash
RECOVERY_FILE="$PWD/compose.recovery-$STAMP.yaml"
cat > "$RECOVERY_FILE" <<YAML
services:
  rails:
    volumes:
      - restored_files:/app/storage
  sidekiq:
    volumes:
      - restored_files:/app/storage
  redis:
    volumes:
      - restored_queue:/data
volumes:
  restored_files:
    external: true
    name: cw_files_$STAMP
  restored_queue:
    external: true
    name: cw_queue_$STAMP
YAML
```

5. На изолированном хосте восстановления укажите исходный список файлов с восстановленными переменными, затем `-f "$OLD_FILE" -f "$RECOVERY_FILE"`. Проверьте объединённую конфигурацию. Поднимите восстановленный Redis и прежний Rails с `--no-deps`, проверьте имя БД и тома, затем пройдите проверки шага 5. Не подключайте старую очередь к актуальной БД без сверки выполненных задач.
6. Запустите Sidekiq и возобновите трафик только после подтверждения целостности и устранения риска повторных отправок. Старые данные и обе копии сохраняйте до завершения проверки.

## 8. Отдельное обновление Zadarma

Текущий релиз не требует обновлять мост одновременно с Chatwoot. Не запускайте импорт истории при смене образов. Для следующего этапа отдельно подготовьте совместимый мост, API-токен участника аккаунта и секрет из менеджера секретов длиной не менее 32 байт.

Для основной АТС переменная Chatwoot называется `ZADARMA_REPORT_TOKEN_<account_id>`, для дополнительной — `ZADARMA_REPORT_TOKEN_<account_id>__<PBX_ID>` с идентификатором в верхнем регистре. На мосте используются `ZADARMA_REPORT_TOKEN` и `ZADARMA_PBX_ID`. Для прежнего подключения оставьте `default`. Для каждой пары аккаунта и АТС используйте свой секрет. Передавайте данные только по HTTPS.

После согласованного подключения администратор меняет номер в **Настройки → Агенты → Редактировать**. Изменения применяются к новым звонкам без перезапуска. Сохраните номера голосовой почты в настройках телефонии. При недоступности API привязок автоматическое назначение по добавочному для этого звонка пропускается.
