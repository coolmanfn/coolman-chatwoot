# Аудит Ruby-зависимостей CoolMan Chatwoot 4.20.3

Исходная проверка коммита `9f4f2fd98` выдала 58 записей. Четыре варианта платформы в lock-файле повторяют одно уведомление gRPC и три уведомления Nokogiri. После объединения по пакету и уведомлению остаётся 46 находок. [Исходный лог GitHub Actions](https://github.com/coolmanfn/coolman-chatwoot/actions/runs/52830917029/job/163540145575)

Для классификации использован граф Bundler с настройкой CE-образа `BUNDLE_WITHOUT=development:test`. В production-набор попадают 14 пакетов с 43 уведомлениями, включая `rdoc` через `railties → irb`. Ещё три пакета с тремя уведомлениями устанавливаются только для разработки или тестов. В столбце применимости указаны известные ограничения платформы, конфигурации и вызовов. Фактические настройки конкретного сервера для этой оценки не требуются.

По данным сканера, 3 находки критические, 7 высокой тяжести, 15 средней, 10 низкой и 11 без оценки. Звёздочка обозначает оценку из бюллетеня самого проекта для находки, получившей `Unknown` в сканере. В частности, разработчики gRPC оценили проблему доверия сертификатам как критическую. Для Oj опубликованной оценки в использованных источниках нет.

## Зависимости production-образа

| Пакет и обновление | Уведомление | Тяжесть | Применимость до обновления |
|---|---|---|---|
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141524](https://nvd.nist.gov/vuln/detail/CVE-2026-141524) | низкая | Подстановка переменных из URI при разборе URI-шаблонов. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141525](https://nvd.nist.gov/vuln/detail/CVE-2026-141525) | средняя | Чрезмерный расход CPU при обработке шаблонов. Указанные платформы MRI 3.2 и TruffleRuby отличаются от MRI 3.4.13 в образе. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141526](https://nvd.nist.gov/vuln/detail/CVE-2026-141526) | средняя | Повышенная нагрузка при сопоставлении соседних переменных в URI-шаблоне. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141527](https://nvd.nist.gov/vuln/detail/CVE-2026-141527) | средняя | Повышенная нагрузка при обработке URI-шаблонов с текстом между выражениями. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141528](https://nvd.nist.gov/vuln/detail/CVE-2026-141528) | средняя | Повышенная нагрузка при обработке шаблонов с несколькими переменными. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141529](https://nvd.nist.gov/vuln/detail/CVE-2026-141529) | низкая | Квадратичное время компиляции некоторых URI-шаблонов. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141530](https://nvd.nist.gov/vuln/detail/CVE-2026-141530) | низкая | Неоднозначное отображение домена в реализации IDNA на Ruby. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141531](https://nvd.nist.gov/vuln/detail/CVE-2026-141531) | низкая | Неоднозначное отображение границ меток доменного имени. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141532](https://nvd.nist.gov/vuln/detail/CVE-2026-141532) | низкая | Неверный выбор хоста при установке origin. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141535](https://nvd.nist.gov/vuln/detail/CVE-2026-141535) | низкая | Неверное удаление скобок из имени хоста. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141536](https://nvd.nist.gov/vuln/detail/CVE-2026-141536) | низкая | Управляющие символы в сериализованном пути HTTP-запроса. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141537](https://nvd.nist.gov/vuln/detail/CVE-2026-141537) | низкая | Большие затраты CPU при нормализации Unicode. Нормализация URL используется в шаблонах WhatsApp. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141538](https://nvd.nist.gov/vuln/detail/CVE-2026-141538) | средняя | Изменение хоста при сериализации данных пользователя URI. |
| `addressable` 2.9.1 → 2.10.0 | [CVE-2026-141539](https://nvd.nist.gov/vuln/detail/CVE-2026-141539) | средняя | Ошибочная нормализация имени хоста при использовании нативного IDNA. |
| `addressable` 2.9.1 → 2.10.0 | [GHSA-w5p3-7836-69vh](https://github.com/sporkmonger/addressable/security/advisories/GHSA-w5p3-7836-69vh) | средняя | После нормализации меняется назначение URL. Нормализация применяется в канале WhatsApp. |
| `bootsnap` 1.16.0 → 1.27.1 | [GHSA-g89x-j74c-fw84](https://github.com/rails/bootsnap/security/advisories/GHSA-g89x-j74c-fw84) | средняя | Кэширование загружаемого кода. Риск зависит от прав записи в каталоги кэша и путей загрузки. |
| `crass` 1.0.8 → 1.0.10 | [GHSA-cpc4-vxpc-8mf7](https://github.com/rgrove/crass/security/advisories/GHSA-cpc4-vxpc-8mf7) | средняя* | Нарушение правил очистки CSS при использовании режима preserve_hacks. |
| `crass` 1.0.8 → 1.0.10 | [GHSA-r354-rvfx-wqvc](https://github.com/rgrove/crass/security/advisories/GHSA-r354-rvfx-wqvc) | средняя* | Изменение смысла CSS при обратной сериализации токенов после очистки. |
| `grpc` 1.72.0 → 1.78.2 | [GHSA-p3vr-xp4c-r8fh](https://github.com/grpc/grpc/security/advisories/GHSA-p3vr-xp4c-r8fh) | критическая* | Устаревшие корневые сертификаты клиента gRPC. Затрагивает TLS-соединения интеграций, использующих встроенный набор доверия. |
| `image_processing` 1.12.2 → 2.3.4 | [GHSA-jm85-wxjw-3vv5](https://github.com/janko/image_processing/security/advisories/GHSA-jm85-wxjw-3vv5) | критическая | Обработка имён операций при создании вариантов вложений и аватаров. Встроенные вызовы задают размеры на сервере. |
| `image_processing` 1.12.2 → 2.3.4 | [GHSA-v99p-m5vm-fqqc](https://github.com/janko/image_processing/security/advisories/GHSA-v99p-m5vm-fqqc) | критическая | Обработка параметров MiniMagick при создании вариантов. В штатном CE используется libvips, MiniMagick доступен при выборе другого процессора. |
| `jwt` 2.10.3 → 2.10.4 | [GHSA-gp6v-qjfx-hrxc](https://github.com/jwt/ruby-jwt/security/advisories/GHSA-gp6v-qjfx-hrxc) | низкая | Проверка времени начала действия токена при некорректном типе поля nbf. |
| `nokogiri` 1.19.5 → 1.19.8 | [GHSA-6hw9-9f4r-6qjx](https://github.com/sparklemotion/nokogiri/security/advisories/GHSA-6hw9-9f4r-6qjx) | высокая | DOM-парсер XML. Условие JRuby отсутствует в Linux-образе с MRI. |
| `nokogiri` 1.19.5 → 1.19.8 | [GHSA-gqcm-cgjr-rj43](https://github.com/sparklemotion/nokogiri/security/advisories/GHSA-gqcm-cgjr-rj43) | высокая | Повышенный расход памяти парсера HTML5. Применимо к обработке внешнего HTML на MRI. |
| `nokogiri` 1.19.5 → 1.19.8 | [GHSA-m2m9-x8hc-cr69](https://github.com/sparklemotion/nokogiri/security/advisories/GHSA-m2m9-x8hc-cr69) | высокая | Потоковый парсер XML. Условие JRuby отсутствует в Linux-образе с MRI. |
| `oauth2` 2.0.22 → 2.1.0 | [GHSA-cmh8-5q25-68v6](https://github.com/ruby-oauth/oauth2/security/advisories/GHSA-cmh8-5q25-68v6) | средняя | Запись секретов запроса токена в лог при включённой отладке OAUTH_DEBUG. |
| `oauth2` 2.0.22 → 2.1.0 | [GHSA-h4fh-g8xf-8255](https://github.com/ruby-oauth/oauth2/security/advisories/GHSA-h4fh-g8xf-8255) | критическая | Утечка учётных данных при перенаправлении OAuth-запроса на другой источник. Затрагивает OAuth-клиенты каналов и интеграций. |
| `oj` 3.17.3 → 3.17.7 | [CVE-2026-133859](https://github.com/advisories/GHSA-7cgx-8vc6-8c3w) | нет оценки | Взаимная блокировка при параллельной обработке JSON. |
| `omniauth` 2.4.1 → 2.4.3 | [GHSA-hrv3-7rwv-g99h](https://github.com/omniauth/omniauth/security/advisories/GHSA-hrv3-7rwv-g99h) | средняя | Повышенная нагрузка при построении AuthHash из данных провайдера входа. |
| `puma` 7.2.3 → 7.2.4 | [GHSA-7q89-p6pc-544r](https://github.com/puma/puma/security/advisories/GHSA-7q89-p6pc-544r) | средняя* | Раскрытие трассировки на управляющем сервере Puma. Штатный config/puma.rb не включает такой сервер. |
| `puma` 7.2.3 → 7.2.4 | [GHSA-9v95-fm6g-2gj5](https://github.com/puma/puma/security/advisories/GHSA-9v95-fm6g-2gj5) | низкая* | Подмена строк журнала через имя аутентифицированного пользователя при его логировании. |
| `puma` 7.2.3 → 7.2.4 | [GHSA-r3wq-wqc8-m4pv](https://github.com/puma/puma/security/advisories/GHSA-r3wq-wqc8-m4pv) | средняя* | Проверка клиентского сертификата в специальном режиме localhost TLS. Штатная конфигурация использует HTTP-порт. |
| `puma` 7.2.3 → 7.2.4 | [GHSA-rhp6-mwcq-4p4c](https://github.com/puma/puma/security/advisories/GHSA-rhp6-mwcq-4p4c) | средняя* | Подмена строк журнала ошибок данными запроса. |
| `puma` 7.2.3 → 7.2.4 | [GHSA-w67v-xw8r-x55m](https://github.com/puma/puma/security/advisories/GHSA-w67v-xw8r-x55m) | средняя* | Расхождения в трактовке HTTP-пути сервером и обратным прокси. |
| `rack` 3.2.8 → 3.2.9 | [CVE-2026-142590](https://nvd.nist.gov/vuln/detail/CVE-2026-142590) | средняя | Разбор заголовков частей multipart и имён параметров. Применимо к загрузкам файлов. |
| `rack` 3.2.8 → 3.2.9 | [CVE-2026-142591](https://nvd.nist.gov/vuln/detail/CVE-2026-142591) | средняя | Расход памяти при обработке строки запроса. |
| `rack` 3.2.8 → 3.2.9 | [CVE-2026-142592](https://nvd.nist.gov/vuln/detail/CVE-2026-142592) | высокая | Высокая нагрузка на CPU при обработке multipart-запросов. |
| `rack` 3.2.8 → 3.2.9 | [CVE-2026-142593](https://nvd.nist.gov/vuln/detail/CVE-2026-142593) | средняя | Выход за корень каталога при использовании Rack::Directory и символических ссылок. Использование этого middleware в конфигурации приложения не обнаружено. |
| `rack` 3.2.8 → 3.2.9 | [CVE-2026-142594](https://nvd.nist.gov/vuln/detail/CVE-2026-142594) | низкая | Расхождения при разборе границ multipart между Rack и прокси. |
| `rdoc` 8.0.0 → 8.2.0 | [GHSA-f2h7-gh53-jh39](https://github.com/ruby/rdoc/security/advisories/GHSA-f2h7-gh53-jh39) | средняя | Доступ другого сайта к документации при ручном запуске сервера предпросмотра RDoc. Rails и Sidekiq его не запускают. |
| `rdoc` 8.0.0 → 8.2.0 | [GHSA-r7hm-9qmr-qfh4](https://github.com/ruby/rdoc/security/advisories/GHSA-r7hm-9qmr-qfh4) | средняя | Обход пути в сервере документации ri при запуске на Windows. CE-образ работает под Linux. |
| `websocket-driver` 0.9.1 → 0.9.2 | [CVE-2026-144293](https://www.cve.org/CVERecord?id=CVE-2026-144293) | высокая | Повышенный расход памяти в устаревших версиях протокола WebSocket при их согласовании. |
| `websocket-driver` 0.9.1 → 0.9.2 | [CVE-2026-144294](https://www.cve.org/CVERecord?id=CVE-2026-144294) | высокая | Расход памяти при завершении соединения WebSocket. Драйвер входит в стек Action Cable. |

## Только development/test

| Пакет и обновление | Уведомление | Тяжесть | Применимость до обновления |
|---|---|---|---|
| `rack-mini-profiler` 4.0.1 → 5.0.2 | [GHSA-vpwq-mhp7-6mvh](https://github.com/MiniProfiler/rack-mini-profiler/security/advisories/GHSA-vpwq-mhp7-6mvh) | средняя* | Отображение неэкранированных данных запроса на странице профилировщика разработки. |
| `simplecov` 0.22.0 → 1.3.3 | [GHSA-v34c-wjr3-v6v9](https://github.com/simplecov-ruby/simplecov/security/advisories/GHSA-v34c-wjr3-v6v9) | низкая* | Чтение постороннего файла во время генерации отчёта покрытия из недоверенного resultset. |
| `tidewave` 0.2.0 → 0.9.2 | [CVE-2026-158256](https://github.com/tidewave-ai/tidewave_rails/security/advisories/GHSA-9fvq-2m75-4m4w) | высокая | Доступ к инструментам разработки при прослушивании на внешнем интерфейсе. |

## Совместимость и повторная проверка

- Версии Chatwoot, Rails и Ruby сохранены. gRPC использует исправление в ветке 1.78, совместимой с текущими Google API и Protobuf 3.25. OAuth2 по умолчанию ограничивает перенаправления между источниками. Параметры для возврата к прежнему поведению не нужны.
- Для вложений выбран ImageProcessing 2.3.4. После минимального исправления 2.0.3 авторы закрыли дополнительные проблемы диспетчеризации операций. В ветке 2.x требуется явно подключить выбранный обработчик. Сборка содержит ruby-vips и MiniMagick с поддержкой политики Active Storage. [История ImageProcessing](https://github.com/janko/image_processing/blob/v2.3.4/CHANGELOG.md)
- SimpleCov 1.x поставляет JSON-форматтер внутри gem. Отчёт по-прежнему записывается в `coverage/coverage.json`. Для внешних потребителей JSON важно изменение схемы статистики групп в 1.x. [История SimpleCov](https://github.com/simplecov-ruby/simplecov/blob/v1.3.3/CHANGELOG.md)
- Аудит проверяет весь `Gemfile.lock`, включая development/test. Для воспроизведения с актуальной базой выполнить команды ниже. Исходный и обновлённый lock-файлы также можно сравнить на одном снимке [ruby-advisory-db](https://github.com/rubysec/ruby-advisory-db/tree/4af01f93f9f360a005fe1ee16048404f568b6aa7). Проверка не охватывает системные пакеты Alpine, зависимости npm и отдельно поставляемый мост Zadarma.

```sh
bundle exec bundle-audit update
bundle exec bundle-audit check
```
