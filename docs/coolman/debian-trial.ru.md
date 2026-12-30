# Пробное развёртывание CoolMan Chatwoot 4.20.3 v1 на Debian

Стенд рассчитан на Community Edition, Docker Engine и Compose v2 на отдельной виртуальной машине Debian 12 или 13. Для сборки предусмотрите от 4 ядер, 12 ГБ памяти, 30 ГБ свободного места на диске с Docker и запас под копии. Используйте хранилище Docker с поддержкой слоёв, например overlay2. При VFS промежуточные слои могут занимать значительно больше места. На малом сервере собирайте образ на другой машине той же архитектуры.

Проверка не требует доступа к рабочей установке. Не запускайте команды из её каталога и не подключайте рабочие тома, файлы окружения, сеть, очередь, балансировщик или сертификаты. Весь жизненный цикл стенда проходит в отдельном Compose-проекте. [Шаблон Compose](compose.trial.yaml) создаёт изолированную сеть, собственные PostgreSQL 16 с pgvector, Redis и три тома. Puma создаёт Unix-сокет в закрытом каталоге стенда. Для браузера локальный процесс socat принимает соединения на `127.0.0.1:14320` и пересылает их в сокет. Веб-приложение и Sidekiq используют одинаковый образ и общий тестовый том вложений.

## 1. Подготовить чистый узел

Установите [Docker Engine и Compose из официального репозитория для Debian](https://docs.docker.com/engine/install/debian/). Убедитесь, что у оператора есть доступ к локальному Docker. Такой доступ даёт широкие права на хосте. Используйте Bash в одной сессии. Проверьте контекст Docker и убедитесь, что это локальный стенд. При занятом порте, старых томах или другом контексте остановитесь.

```bash
set -euo pipefail
umask 077
sudo apt-get update
sudo apt-get install -y ca-certificates git curl openssl iproute2 socat
docker context show
docker info --format '{{.Name}} {{.Driver}} {{.DockerRootDir}}'
docker compose version
test -z "$(ss -H -ltn 'sport = :14320')"
test -z "$(docker volume ls -q --filter label=com.docker.compose.project=cwtrial)"
test -z "$(docker ps -aq --filter label=com.docker.compose.project=cwtrial)"
LAB="$HOME/cwtrial"
mkdir -m 700 "$LAB"
cd "$LAB"
```

## 2. Выбрать проверенный код и собрать образ

Задайте `RELEASE_SHA` полным SHA коммита из [PR №1](https://github.com/coolmanfn/coolman-chatwoot/pull/1). Для повторения первоначальной проверки графиков использован код `44c8fa528c9253d137a2d10113273a2525df8ac5`. Для более поздней ревизии сверьте список миграций. Исходники стенда берутся из новой копии Git без рабочих переопределений. Не добавляйте токены в URL Git.

```bash
: "${RELEASE_SHA:?Укажите проверенный SHA}"
[[ "$RELEASE_SHA" =~ ^[0-9a-f]{40}$ ]]
git clone --branch release/coolman-4.20.3-v1 --single-branch \
  https://github.com/coolmanfn/coolman-chatwoot.git "$LAB/src"
git -C src merge-base --is-ancestor "$RELEASE_SHA" HEAD
git -C src checkout --detach "$RELEASE_SHA"
test "$(cat src/VERSION_CW)" = 4.20.3
test -z "$(git -C src status --porcelain)"
TRIAL_IMAGE="coolman-chatwoot:4.20.3-v1-ce-${RELEASE_SHA:0:12}"
printf '\nenterprise\nspec/enterprise\n' >> src/.dockerignore
printf '\nENV CW_EDITION="ce"\n' >> src/docker/Dockerfile
docker build -f src/docker/Dockerfile --build-arg NODE_OPTIONS="--max-old-space-size=5376 --openssl-legacy-provider" \
  --label "org.opencontainers.image.revision=$RELEASE_SHA" -t "$TRIAL_IMAGE" src
```

Если образ уже собран на отдельной машине, вместо повторной сборки перенесите архив через доверенный канал. На машине сборки выполните `docker image save "$TRIAL_IMAGE" | gzip > cw-ce.tar.gz` и `sha256sum cw-ce.tar.gz > cw-ce.tar.gz.sha256`. После проверки источника и контрольной суммы на стенде выполните `docker image load -i cw-ce.tar.gz`. Для любого способа проверьте идентификатор, версию, метку редакции и наличие собранных ресурсов.

```bash
test "$(docker run --rm --network none --entrypoint cat "$TRIAL_IMAGE" /app/.git_sha)" = "$RELEASE_SHA"
docker run --rm --network none --entrypoint sh "$TRIAL_IMAGE" -ec '
  test "$(cat /app/VERSION_CW)" = 4.20.3
  test "$RAILS_ENV" = production
  test "$CW_EDITION" = ce
  test ! -d /app/enterprise
  test -s /app/public/vite/.vite/manifest.json
  test -s /app/public/packs/js/sdk.js'
docker image inspect "$TRIAL_IMAGE" --format '{{.Id}}'
```

## 3. Изолировать конфигурацию

Скопируйте шаблон из ветки. Если проверяемый коммит предшествует появлению инструкции, возьмите шаблон из последнего проверенного коммита документации этого PR. Единственный обязательный файл переменных находится вне Git. Никогда не публикуйте его и полный вывод `docker compose config`.

```bash
git -C src show origin/release/coolman-4.20.3-v1:docs/coolman/compose.trial.yaml > compose.trial.yaml
mkdir -m 700 socket
test ! -e trial.env
{
  printf 'TRIAL_IMAGE=%s\n' "$TRIAL_IMAGE"
  printf 'SECRET_KEY_BASE=%s\n' "$(openssl rand -hex 64)"
  for key in POSTGRES_PASSWORD REDIS_PASSWORD ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY \
    ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT
  do
    printf '%s=%s\n' "$key" "$(openssl rand -hex 16)"
  done
} > trial.env
chmod 600 trial.env
trial() {
  docker compose -p cwtrial --project-directory "$LAB" --env-file "$LAB/trial.env" -f "$LAB/compose.trial.yaml" "$@"
}
trial config --quiet
trial config --images
trial pull postgres redis
trial up -d --wait postgres redis
docker network inspect cwtrial_default --format '{{.Internal}}'
trial exec -T postgres psql -U postgres -d cwtrial -Atc 'SELECT current_database(), count(*) FROM pg_tables WHERE schemaname = $$public$$'
trial exec -T redis sh -ec 'REDISCLI_AUTH="$REDIS_PASSWORD" redis-cli DBSIZE'
```

Ожидаются `true`, `cwtrial|0` и `0`. Не продолжайте с непустыми томами. Внешний сетевой доступ при запуске приложения должен быть закрыт, включая исходящие запросы через прокси и доступ к рабочим сервисам через адрес хоста. Не монтируйте сокет Docker. Исключите из окружения контейнеров переменные HTTP-прокси, если Docker автоматически добавляет их. На отдельной машине дополнительно закройте исходящий трафик на уровне гипервизора после загрузки образов.

## 4. Выбрать один сценарий БД

### А. Чистая установка

```bash
trial run --rm --no-deps rails bundle exec rails db:chatwoot_prepare
```

Первый вход откроет создание тестового администратора. Используйте только вымышленные контакты. Сохраните тестовые ключи до окончания проверки.

### Б. Репетиция обновления с 4.20.3

Вместо шага А используйте заранее подготовленный обезличенный дамп PostgreSQL в формате `pg_dump -Fc` с исходной схемой 4.20.3 и совместимые тестовые файлы. Рабочие секреты и провайдеры должны быть удалены из копии до запуска. Зашифрованные значения требуют соответствующих ключей. Для репетиции с новыми ключами заранее замените или перешифруйте тестовые значения в изолированной копии. Успешное чтение записей с новыми ключами само по себе не проверяет расшифровку исходных токенов.

```bash
test -s "$LAB/trial.dump"
trial exec -T postgres pg_restore --exit-on-error --no-owner --no-privileges -U postgres -d cwtrial < "$LAB/trial.dump"
check_rows() {
  trial exec -T postgres psql -X -U postgres -d cwtrial -v ON_ERROR_STOP=1 -Atc '
    SELECT (SELECT count(*) FROM accounts), (SELECT count(*) FROM users),
      (SELECT count(*) FROM conversations), (SELECT count(*) FROM messages),
      (SELECT count(*) FROM attachments), (SELECT count(*) FROM active_storage_blobs),
      (SELECT count(*) FROM custom_filters), (SELECT count(*) FROM integrations_hooks),
      (SELECT count(*) FROM webhooks)'
}
check_rows > before.txt
trial run --rm --no-deps rails bundle exec rails db:migrate:status
```

Проверьте ожидающие миграции по [CHANGELOG](../../CHANGELOG.md). Для исходной схемы ожидаются четыре. При расхождении остановитесь. Для тестового архива локальных вложений проверьте, что внутри только относительные пути и обычные файлы из тестового хранилища. Загружайте архив только в пустой том. Для внешнего объектного хранилища используйте подготовленную локальную копию с согласованными ключами и именем сервиса Active Storage. Не давайте стенду доступ к боевому бакету.

```bash
if test -s "$LAB/trial-storage.tar"; then
  trial run --rm -T --no-deps --entrypoint sh rails -ec \
    'test -z "$(ls -A /app/storage)" && tar -C /app/storage -xpf -' < "$LAB/trial-storage.tar"
fi
trial run --rm --no-deps rails bundle exec rails db:migrate
check_rows > after.txt
diff -u before.txt after.txt
```

Не восстанавливайте очередь Redis с реальными заданиями. Не выполняйте начальную загрузку схемы поверх копии. На этом этапе оставьте Sidekiq выключенным.

## 5. Проверить приложение

```bash
trial run --rm --no-deps rails bundle exec rails db:abort_if_pending_migrations
trial run --rm --no-deps rails bundle exec rails runner \
  'abort unless Rails.env.production? && !ChatwootApp.enterprise? && ActiveRecord::Base.connection.current_database == "cwtrial" && ActiveStorage::Blob.service.name.to_s == "local"'
trial up -d --no-deps rails
trial ps
curl -fsS --retry 18 --retry-delay 5 --retry-all-errors --unix-socket "$LAB/socket/http.sock" http://localhost/health
socat TCP4-LISTEN:14320,bind=127.0.0.1,reuseaddr,fork UNIX-CONNECT:"$LAB/socket/http.sock" &
TRIAL_RELAY_PID=$!
curl -fsS --retry 3 --retry-connrefused http://127.0.0.1:14320/health
```

С компьютера оператора откройте SSH-туннель `ssh -N -L 14320:127.0.0.1:14320 "$TRIAL_HOST"`, где `TRIAL_HOST` указывает на тестовую машину. Откройте `http://127.0.0.1:14320`. При отсутствии ответа сначала проверьте журнал Rails и сетевую политику Docker. Не публикуйте порт наружу. Убедитесь, что браузер не отправляет данные в рабочие виджеты или аналитику. Не используйте браузерную сессию рабочей установки.

- Проверьте старые диалоги и вложения по ID. Загрузите и скачайте новый тестовый файл. Пересоздайте Rails командой `trial up -d --no-deps --force-recreate rails` и повторите скачивание.
- В отчётах агентов и каналов выберите один период. Проверьте дни без активности, границу недели и смену месяца. Два публичных ответа в разные дни одного тикета дают две отправки и один уникальный диалог в итоге. Переключение графиков оставляет общую таблицу на месте.
- Смените язык на русский. Проверьте подписанные сообщения, предпросмотр, отображаемое имя, выбор доступа к папке, самоназначение и поле внутреннего номера. Проверяйте статистику телефонии только на тестовых записях. Не подключайте действующий мост.

## 6. Проверить локальные доработки и очередь

Ведите перечень отдельно подключаемых расширений вне репозитория. При первом запуске исключите сервисы искусственного интеллекта и маршрутизации Slack, а также локальный Ruby-инициализатор фильтрации входящих. Сопоставьте их с чистым 4.20.3 на основании разрешённой копии исходников и перечня томов. Зафиксируйте версию, контрольную сумму, путь назначения и применение к Rails и Sidekiq. Не копируйте целиком дерево исходников, `config` или `/app` поверх образа.

Если необходим тест инициализатора, проверьте его код на внешние обращения, подмены методов и зависимости. Подключайте только проверенную тестовую копию отдельным override-файлом с `read_only: true` по подтверждённому пути. Повторно проверьте загрузку приложения и заданий. Сравните входящее сообщение, ответ агента, приватную заметку и повторную доставку на локальных фиктивных получателях. Рабочие Webhook URL и токены использовать нельзя. При отсутствии исходников или тестовых получателей совместимость расширения остаётся неподтверждённой.

После проверки изоляции и исключения реальных получателей запустите worker. Журналы просматривайте локально.

```bash
trial up -d --no-deps sidekiq
trial ps
trial logs --tail 40 sidekiq
trial exec -T rails bundle exec rails runner 'require "sidekiq/api"; abort if Sidekiq::ProcessSet.new.size.zero?'
```

## 7. Остановить и повторить

Закройте браузерный доступ командой `kill "$TRIAL_RELAY_PID"` в той же сессии Bash. `trial stop` сохраняет контейнеры и данные. `trial down` удаляет только контейнеры и сеть этого проекта, именованные тома сохраняются. Не используйте `down -v`. Для повторения с нуля подготовьте новую VM или новый каталог, имя проекта, порт и секреты. Для отката проверки к исходному 4.20.3 восстанавливайте исходную обезличенную копию в новый комплект томов. Не выполняйте обратную миграцию поверх новых периодов владения номерами.

Результаты стенда не разрешают переключение рабочего сервера. Отдельно изучите [порядок резервирования и отката](docker-upgrade.ru.md).
