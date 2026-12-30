# CoolMan Chatwoot · CHANGELOG

## 4.20.3 v1 · Первый выпуск / First release

База / Upstream — Chatwoot `4.20.3` · `bd8fd880b44165deb1e44b1e832764747929e88b`.

### Для пользователей

- Обновлены Ruby-зависимости production-образа и среды разработки. [Разбор всех уведомлений bundle-audit](docs/coolman/bundle-audit.ru.md)

- Графики по дням, неделям и месяцам показывают динамику выбранного показателя для всех или одного агента либо канала. Уникальные диалоги за период считаются отдельным запросом. Добавлены русские переводы и [инструкция для пробного запуска на Debian](docs/coolman/debian-trial.ru.md).
- Добавлены таблицы и графики участия по агентам и каналам с выбором периода. Отдельно считаются публичные исходящие сообщения и уникальные диалоги.
- В профиле появились подписи по каналам с предпросмотром и Friendly Name для поддерживаемых режимов почты и виджета.
- Папки диалогов можно открывать всем или выбранным сотрудникам. Получатель может назначить себе тикет в пределах своих прав.
- В редактор агента добавлено необязательное поле внутреннего номера Zadarma. Привязки разделены по аккаунтам и АТС. Смена владельца сохраняет историю.
- Добавлены приём статистики через защищённый API и четыре показателя Zadarma. Неизвестные соответствия показаны отдельно. Данные встроенной телефонии Enterprise учитываются отдельно.

### For users

- View a daily, weekly or monthly trend for all agents or inboxes, or select one. Distinct period totals are computed independently. Added Russian translations and an isolated Debian trial configuration.
- Compare outgoing message volume and distinct conversations by agent or inbox over a chosen period.
- Preview inbox-specific signatures and use a Friendly Name in supported email and web widget modes.
- Share individual conversation folders with everyone or selected teammates. Existing conversation permissions still govern self-assignment.
- Manage an optional PBX extension in the agent editor. Assignment periods preserve prior ownership per account and PBX.
- Ingest Zadarma statistics through an authenticated API. Reports separate inbound answers, outbound attempts, outbound connections and verified callbacks from built-in Enterprise calling metrics. Unknown mappings remain visible.

### Обновление / Upgrade

| Миграция / Migration | Назначение / Purpose |
|---|---|
| `20261229201723` | Права папок / Folder access |
| `20261229201732` | Настройки агента по каналам / Inbox identities |
| `20261230002128` | Звонки и привязки / Call records and mappings |
| `20261230005352` | АТС и периоды владения / PBX scope and assignment history |

Для действующей установки необходимы согласованные резервные копии PostgreSQL, вложений, очередей и конфигурации. Обновляйте Rails и Sidekiq одним образом. Автоматический откат схемы может привести к потере данных. Миграция истории блокирует откат при наличии новых периодов или дополнительных АТС.

Back up the database, storage, queues and configuration together. Run the same image for Rails and Sidekiq. The history migration blocks an unsafe downgrade when ownership periods or additional PBXs exist. The bridge, provider credentials and historical import are outside this release.

[Порядок перехода и отката / Docker upgrade and rollback](docs/coolman/docker-upgrade.ru.md)
