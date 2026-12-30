# CoolMan Chatwoot · 4.20.3 v1

[Русский](#ru) · [English](#en) · [Docker](docs/coolman/docker-upgrade.ru.md) · [Стенд Debian](docs/coolman/debian-trial.ru.md) · [CHANGELOG](CHANGELOG.md)

<a id="ru"></a>
## Русский

Первая сборка CoolMan на базе Chatwoot 4.20.3. Версия исходного приложения сохранена в `VERSION_CW`. Для своей сборки используйте отдельный тег образа и проверенный SHA коммита.

| Где открыть | Что изменилось |
|---|---|
| Отчёты → Агенты или Каналы | Выберите период, чтобы сравнить всех агентов или каналы в таблице с графиками. Учитываются публичные исходящие сообщения и число разных диалогов с такими сообщениями. Два ответа в одном диалоге дают две отправки и один диалог. |
| Настройки профиля → Подпись | Выберите канал, сохраните подпись и проверьте её в редакторе перед отправкой. Для почты и веб-виджета можно задать Friendly Name. Очистите переопределение, чтобы вернуться к общим настройкам. |
| Диалоги → Папки | Владелец открывает каждую папку всем или выбранным сотрудникам. Получатель может назначить себе доступный тикет. Права на каналы и диалоги сохраняются. Изменять папку и управлять доступом может её владелец. |
| Настройки → Агенты → Редактировать | Администратор может указать «Внутренний номер Zadarma» или очистить поле. Поддерживаются 1–6 цифр, включая ведущие нули. Номер уникален в паре «аккаунт и АТС». Для передачи номера сначала освободите его у предыдущего владельца. |
| Отчёты → Участие | После импорта отображаются отвеченные входящие, все исходящие, успешные исходящие и подтверждённые перезвоны Zadarma. Неизвестные добавочные и каналы выделены отдельно. |

В разделе **Динамика и итоги за период** выберите всех агентов или каналы либо одну строку, затем нажмите на карточку показателя. График можно переключать по дням, неделям и месяцам. Используется часовой пояс браузера. Неделя начинается в понедельник, неполные интервалы ограничены выбранными датами. Если два агента ответили в одном диалоге в разные дни, на графике каждого дня будет по одному диалогу. За весь период в общей карточке будет один уникальный диалог. Сравнительная таблица сохраняет все строки независимо от выбора на графике.

В отчёте по агентам автором считается сотрудник, отправивший сообщение. В отчёт по каналам входят и автоматические ответы. Приватные заметки, сообщения со статусом ошибки и события голосовых вызовов исключены. Уникальные диалоги считаются отдельно в каждой строке. Один диалог может попасть к нескольким агентам.

**Телефония подключается отдельно.** Этот репозиторий содержит сторону Chatwoot. Для новых звонков нужен совместимый мост. После подключения он получает назначения через защищённый API без перезапуска при изменении номера. Голосовые ящики остаются в настройках телефонии. Входящий ответ требует добавочного и исключает голосовую почту. Успешный исходящий означает соединение по данным АТС, включая возможный автоответчик. Перезвон учитывается только при подтверждённой связи с пропущенным входящим.

Изменение номера в профиле агента действует с момента сохранения. Приоритет имеет ID агента, сохранённый со звонком. Для поздно поступивших данных без ID учитывается владелец на момент начала вызова. При первом сопоставлении через **Map Zadarma extensions** в отчёте можно атрибутировать прошлые звонки. Используйте эту возможность только при подтверждённом владельце за весь период.

Перед заменой образа изучите [инструкцию по переходу и откату](docs/coolman/docker-upgrade.ru.md). Сначала проверьте восстановление резервной копии в изолированной среде.

<a id="en"></a>
## English

CoolMan v1 builds on Chatwoot 4.20.3. The upstream version remains in `VERSION_CW`. Identify your build with a separate image tag and a reviewed commit SHA.

| Location | How to use the feature |
|---|---|
| Reports → Agents or Inboxes | Choose a period to compare all agents or inboxes in a table with bar charts. Two public replies in the same conversation count as two outgoing messages and one distinct conversation. |
| Profile settings → Message signature | Select an inbox, save a signature and preview it in the composer. Email and website inboxes also support a Friendly Name where the sender mode permits it. Clear an override to inherit the default. |
| Conversations → Folders | Share each folder with everyone or selected agents. Recipients can assign eligible conversations to themselves within existing permissions. Only the owner can edit the folder or change sharing. |
| Settings → Agents → Edit | Administrators can enter or clear a Zadarma extension. Use 1–6 digits, including leading zeros. An extension has one active owner per account and PBX. Release a number before assigning it to another agent. |
| Reports → Participation | Once data arrives, compare answered inbound calls, outbound attempts, connected outbound calls and confirmed callbacks. Unmapped extensions and unknown inboxes have separate rows. |

Under **Trends and period totals**, select everyone or one agent or inbox. Choose a metric card to show daily, weekly or monthly bars in the browser's time zone. Weeks start on Monday. The first and last buckets are clipped to the date range. If two agents reply in the same conversation on different days, each day shows one conversation and the overall period total stays at one. The comparison table still shows all rows. A [Debian trial guide](docs/coolman/debian-trial.ru.md) is available in Russian.

Agent totals follow the author of each public outgoing message. Inbox totals include automated replies. Private notes, failed messages and voice-call events are excluded. Distinct conversations are counted per row, so several agents can receive credit for the same conversation.

**The Zadarma bridge ships separately.** A compatible bridge reads assignments from the protected API for each new call. Mapping changes require no restart. Configure voicemail extensions in the telephony system. An inbound answer requires an extension and excludes voicemail. An outbound connection may include a machine pickup. A callback requires an explicit link to a missed inbound call and counts even if the attempt did not connect.

Agent settings preserve ownership history. A recorded agent ID takes precedence. Late imports without an ID use the owner at call start. The first assignment through **Map Zadarma extensions** in reports can resolve earlier unassigned calls. Use it only when the owner is known for the full period.

See the [Docker upgrade and rollback guide in Russian](docs/coolman/docker-upgrade.ru.md) and the [release notes](CHANGELOG.md). The upstream [license](LICENSE) and the separate [Enterprise terms](enterprise/LICENSE) continue to apply. Keep the same edition as your existing installation.

---

## Upstream Chatwoot

<img src="./.github/screenshots/header.png#gh-light-mode-only" width="100%" alt="Header light mode"/>
<img src="./.github/screenshots/header-dark.png#gh-dark-mode-only" width="100%" alt="Header dark mode"/>

___

# Chatwoot

The modern customer support platform, an open-source alternative to Intercom, Zendesk, Salesforce Service Cloud etc.

<p>
  <img src="https://img.shields.io/circleci/build/github/chatwoot/chatwoot" alt="CircleCI Badge">
    <a href="https://hub.docker.com/r/chatwoot/chatwoot/"><img src="https://img.shields.io/docker/pulls/chatwoot/chatwoot" alt="Docker Pull Badge"></a>
  <a href="https://hub.docker.com/r/chatwoot/chatwoot/"><img src="https://img.shields.io/docker/cloud/build/chatwoot/chatwoot" alt="Docker Build Badge"></a>
  <img src="https://img.shields.io/github/commit-activity/m/chatwoot/chatwoot" alt="Commits-per-month">
  <a title="Crowdin" target="_self" href="https://chatwoot.crowdin.com/chatwoot"><img src="https://badges.crowdin.net/e/37ced7eba411064bd792feb3b7a28b16/localized.svg"></a>
  <a href="https://discord.gg/cJXdrwS"><img src="https://img.shields.io/discord/647412545203994635" alt="Discord"></a>
  <a href="https://status.chatwoot.com"><img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fchatwoot%2Fstatus%2Fmaster%2Fapi%2Fchatwoot%2Fuptime.json" alt="uptime"></a>
  <a href="https://status.chatwoot.com"><img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fchatwoot%2Fstatus%2Fmaster%2Fapi%2Fchatwoot%2Fresponse-time.json" alt="response time"></a>
  <a href="https://artifacthub.io/packages/helm/chatwoot/chatwoot"><img src="https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/artifact-hub" alt="Artifact HUB"></a>
</p>


<p>
  <a href="https://heroku.com/deploy?template=https://github.com/chatwoot/chatwoot/tree/master" alt="Deploy to Heroku">
     <img width="150" alt="Deploy" src="https://www.herokucdn.com/deploy/button.svg"/>
  </a>
  <a href="https://marketplace.digitalocean.com/apps/chatwoot?refcode=f2238426a2a8" alt="Deploy to DigitalOcean">
     <img width="200" alt="Deploy to DO" src="https://www.deploytodo.com/do-btn-blue.svg"/>
  </a>
</p>

<img src="./.github/screenshots/dashboard.png#gh-light-mode-only" width="100%" alt="Chat dashboard dark mode"/>
<img src="./.github/screenshots/dashboard-dark.png#gh-dark-mode-only" width="100%" alt="Chat dashboard"/>

---

Chatwoot is the modern, open-source, and self-hosted customer support platform designed to help businesses deliver exceptional customer support experience. Built for scale and flexibility, Chatwoot gives you full control over your customer data while providing powerful tools to manage conversations across channels.

### ✨ Captain – AI Agent for Support

Supercharge your support with Captain, Chatwoot’s AI agent. Captain helps automate responses, handle common queries, and reduce agent workload—ensuring customers get instant, accurate answers. With Captain, your team can focus on complex conversations while routine questions are resolved automatically. Read more about Captain [here](https://chwt.app/captain-docs).

### 💬 Omnichannel Support Desk

Chatwoot centralizes all customer conversations into one powerful inbox, no matter where your customers reach out from. It supports live chat on your website, email, Facebook, Instagram, Twitter, WhatsApp, Telegram, Line, SMS etc.

### 📚 Help center portal

Publish help articles, FAQs, and guides through the built-in Help Center Portal. Enable customers to find answers on their own, reduce repetitive queries, and keep your support team focused on more complex issues.

### 🗂️ Other features

#### Collaboration & Productivity

- Private Notes and @mentions for internal team discussions.
- Labels to organize and categorize conversations.
- Keyboard Shortcuts and a Command Bar for quick navigation.
- Canned Responses to reply faster to frequently asked questions.
- Auto-Assignment to route conversations based on agent availability.
- Multi-lingual Support to serve customers in multiple languages.
- Custom Views and Filters for better inbox organization.
- Business Hours and Auto-Responders to manage response expectations.
- Teams and Automation tools for scaling support workflows.
- Agent Capacity Management to balance workload across the team.

#### Customer Data & Segmentation
- Contact Management with profiles and interaction history.
- Contact Segments and Notes for targeted communication.
- Campaigns to proactively engage customers.
- Custom Attributes for storing additional customer data.
- Pre-Chat Forms to collect user information before starting conversations.

#### Integrations
- Slack Integration to manage conversations directly from Slack.
- Dialogflow Integration for chatbot automation.
- Dashboard Apps to embed internal tools within Chatwoot.
- Shopify Integration to view and manage customer orders right within Chatwoot.
- Use Google Translate to translate messages from your customers in realtime.
- Create and manage Linear tickets within Chatwoot.

#### Reports & Insights
- Live View of ongoing conversations for real-time monitoring.
- Conversation, Agent, Inbox, Label, and Team Reports for operational visibility.
- CSAT Reports to measure customer satisfaction.
- Downloadable Reports for offline analysis and reporting.


## Documentation

Detailed documentation is available at [chatwoot.com/help-center](https://www.chatwoot.com/help-center).

## Translation process

The translation process for Chatwoot web and mobile app is managed at [https://translate.chatwoot.com](https://translate.chatwoot.com) using Crowdin. Please read the [translation guide](https://www.chatwoot.com/docs/contributing/translating-chatwoot-to-your-language) for contributing to Chatwoot.

## Branching model

We use the [git-flow](https://nvie.com/posts/a-successful-git-branching-model/) branching model. The base branch is `develop`.
If you are looking for a stable version, please use the `master` or tags labelled as `v1.x.x`.

## Deployment

### Heroku one-click deploy

Deploying Chatwoot to Heroku is a breeze. It's as simple as clicking this button:

[![Deploy](https://www.herokucdn.com/deploy/button.svg)](https://heroku.com/deploy?template=https://github.com/chatwoot/chatwoot/tree/master)

Follow this [link](https://www.chatwoot.com/docs/environment-variables) to understand setting the correct environment variables for the app to work with all the features. There might be breakages if you do not set the relevant environment variables.


### DigitalOcean 1-Click Kubernetes deployment

Chatwoot now supports 1-Click deployment to DigitalOcean as a kubernetes app.

<a href="https://marketplace.digitalocean.com/apps/chatwoot?refcode=f2238426a2a8" alt="Deploy to DigitalOcean">
  <img width="200" alt="Deploy to DO" src="https://www.deploytodo.com/do-btn-blue.svg"/>
</a>

### Other deployment options

For other supported options, checkout our [deployment page](https://chatwoot.com/deploy).

## Security

Looking to report a vulnerability? Please refer our [SECURITY.md](./SECURITY.md) file.

## Community

If you need help or just want to hang out, come, say hi on our [Discord](https://discord.gg/cJXdrwS) server.

## Contributors

Thanks goes to all these [wonderful people](https://www.chatwoot.com/docs/contributors):

<a href="https://github.com/chatwoot/chatwoot/graphs/contributors"><img src="https://opencollective.com/chatwoot/contributors.svg?width=890&button=false" /></a>


*Chatwoot* &copy; 2017-2026, Chatwoot Inc - Released under the MIT License.
