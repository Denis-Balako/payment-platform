# Маршрут разработки Payment Platform

Платёжный процессинг без реальных денег: свой ledger, эмулятор банка и вся инфраструктура вокруг. Фазы выстроены по зависимостям, поэтому лучше идти по порядку.

Источник: https://claude.ai/artifact/HQAFg5qw5jVuovaxZiTmyr (там же интерактивный прогресс и заметки). Этот файл — выгрузка текста маршрута плюс учебные материалы к каждой фазе.

Отмечай выполненное, меняя `[ ]` на `[x]`.

## Покрытие технологий

| Тема | Задачи |
|---|---|
| Kafka: Schema Registry (Avro/Protobuf) | 2.1, 2.2 |
| Kafka: consumer groups + rebalancing | 2.4, 2.5, 2.6, 9.4 |
| Kafka: exactly-once (idempotent producer + транзакции) | 2.3, 2.7, 8.2, 9.4 |
| Kafka: Testcontainers в тестах | 2.8, 8.1 |
| Redis: TTL-стратегии | 1.3, 1.4, 7.2, 9.1 |
| Redis: eviction policies | 1.5 |
| Redis: distributed lock | 1.6, 9.2 |
| Spring Boot: auto-configuration tuning | 0.4 |
| Spring Boot: profiles | 0.3 |
| Spring Boot: custom Actuator endpoints | 6.1, 6.2, 6.3, 8.5 |
| Spring AOP | 1.7, 6.5 |
| Security: RBAC | 4.4, 7.5 |
| Security: method security | 4.5 |
| Security: CORS / CSRF | 4.7, 4.8 |
| WebFlux | 5.1, 5.2, 5.3, 5.4, 5.5, 7.3 |
| Resilience4j | 3.2, 3.3, 3.4, 3.6, 8.2, 9.3 |
| OAuth2 / JWT | 4.1, 4.2, 4.3, 4.6, 5.4, 7.1 |
| Micrometer: custom metrics | 3.6, 6.4, 6.5, 6.6, 8.3 |

---

## Фаза 0. Фундамент

Репозиторий, инфраструктура в Docker и первые Spring Boot-настройки. Без этого дальше не стартовать.

- [x] **0.1 Монорепо и мультимодульная сборка**

  Gradle или Maven multi-module: `common`, `payment-api`, `orchestrator`, `ledger-service`, `bank-simulator`, `notification-service`, `audit-service`. Общие версии зависимостей вынеси в BOM или version catalog.

  **Готово, когда:** одна команда собирает все модули, CI-заготовка запускает сборку.

  **Заметки:** *была сложность с объявлением проектов в главном файле settings.gradle.kts. Сначала я просто создавал папки с названиями модулей в главной папке src, а потом создал их в корневой папке проекта и создал их через интерактивное меню New -> Module, благодаря чему сразу создались все нужные файлы Spring Boot.
  Также при имплементации билда через buildSrc я не удалил settings.gradle.kts , через что каждый модуль собирался отдельно сам и не видел созданных плагинов buildSrc.*

- [x] **0.2 docker-compose с инфраструктурой**

  Postgres, Redis, Kafka (KRaft, без ZooKeeper), Schema Registry, Kafka UI (AKHQ или Redpanda Console), Keycloak, Prometheus, Grafana. Добавь healthcheck каждому контейнеру.

  **Готово, когда:** `docker compose up` поднимает всё, все сервисы healthy, Kafka UI открывается.

  **Заметки:** *Keycloak не стартовал с ошибкой `schema "keycloak" does not exist`. Я думал, что он сам создаёт схему в БД, но он создаёт только таблицы, а схему  
  при `KC_DB_SCHEMA` нужно создать заранее. Решил это отдельной БД `keycloak`, которую создаёт init-скрипт в `/docker-entrypoint-initdb.d`. Скрипты оттуда         
  выполняются только при первом запуске на пустом томе, поэтому пришлось сделать `docker compose down -v`.                                                         
  Redpanda Console падала с ошибкой `'kafka' has invalid keys: schemaRegistry`: в новых версиях блок `schemaRegistry` лежит на верхнем уровне конфига, а не внутри
  `kafka`.                                                                                                                                                         
  У Kafka два листенера: `localhost:9092` для приложений на хосте и `kafka:19092` для контейнеров в сети compose. Брокер отдаёт клиенту свой advertised-адрес, а   
  `localhost` внутри контейнера указывает на сам контейнер, поэтому одного адреса для всех не хватает.                                                             
  Для `schema-registry` и `kafka-ui` использую `depends_on` с `condition: service_healthy`: без этого Compose ждёт только запуска контейнера, а не готовности Kafka
  принимать подключения.*

- [ ] **0.3 Profiles: local / test / prod**

  `application-{profile}.yml`, бины через `@Profile` (например, `FakeBankClient` в local и `HttpBankClient` в prod), типобезопасный `@ConfigurationProperties` с `@Validated`. Пойми порядок приоритета источников конфигурации.

  **Готово, когда:** один и тот же сервис стартует в трёх профилях с разным поведением; невалидный конфиг роняет старт с понятной ошибкой.

  **Темы:** Spring Boot: profiles

- [ ] **0.4 Тюнинг auto-configuration**

  Запусти с `--debug` и прочитай Conditions Evaluation Report: что включилось и почему. Исключи лишнее через `spring.autoconfigure.exclude`. Затем напиши свою `@AutoConfiguration` с `@ConditionalOnProperty` и `@ConditionalOnMissingBean` (например, общий модуль метрик для всех сервисов).

  **Готово, когда:** свой автоконфиг подключается через `AutoConfiguration.imports`, отключается свойством и уступает пользовательскому бину.

  **Темы:** Spring Boot: auto-configuration tuning

### Материалы

- Gradle, multi-project builds: https://docs.gradle.org/current/userguide/multi_project_builds.html
- Gradle, convention plugins (общая логика сборки): https://docs.gradle.org/current/userguide/sharing_build_logic_between_subprojects.html
- Gradle, version catalogs: https://docs.gradle.org/current/userguide/version_catalogs.html
- Spring, Creating a Multi Module Project: https://spring.io/guides/gs/multi-module
- Docker Compose: https://docs.docker.com/compose/
- Spring Boot, profiles: https://docs.spring.io/spring-boot/reference/features/profiles.html
- Spring Boot, externalized configuration (порядок источников, `@ConfigurationProperties`): https://docs.spring.io/spring-boot/reference/features/external-config.html
- Spring Boot, creating your own auto-configuration: https://docs.spring.io/spring-boot/reference/features/developing-auto-configuration.html

---

## Фаза 1. Ledger и payment-api: Redis и AOP

Ядро: счета, проводки, приём платежа. Здесь же отрабатываешь Redis по-настоящему: идемпотентность, TTL, eviction, блокировки.

- [ ] **1.1 Схема ledger в Postgres**

  Таблицы `accounts`, `ledger_entries` (двойная запись: debit/credit), `payments`. Миграции через Flyway. Суммы храни в minor units (`long`) или `BigDecimal`, никогда в `double`.

  **Готово, когда:** тест подтверждает инвариант: сумма debit равна сумме credit после любой серии операций.

- [ ] **1.2 REST API платежей**

  `POST /payments`, `GET /payments/{id}`, `GET /accounts/{id}/balance`. Bean Validation, ошибки в формате RFC 7807 (`ProblemDetail`).

  **Готово, когда:** платёж создаётся, баланс пересчитывается, ошибки валидации возвращаются единым форматом.

- [ ] **1.3 Идемпотентность через Redis**

  Заголовок `Idempotency-Key`. Ключ пишется через `SET key value NX EX` со статусом IN_PROGRESS, затем COMPLETED вместе с ответом. Повтор возвращает тот же ответ; тот же ключ с другим телом запроса даёт 422.

  **Готово, когда:** два одинаковых запроса подряд создают один платёж и возвращают идентичный ответ.

  **Темы:** Redis: TTL-стратегии

- [ ] **1.4 TTL-стратегии**

  Сравни на практике: фиксированный TTL (idempotency-ключи, 24 ч), скользящий TTL с `EXPIRE` при чтении (сессии), jitter у TTL кэша против stampede, negative caching. Реализуй cache-aside для баланса счёта с jitter.

  **Готово, когда:** в `docs/redis-ttl.md` описано, какая стратегия где применена и почему; тест показывает разброс TTL.

  **Темы:** Redis: TTL-стратегии

- [ ] **1.5 Eviction policies**

  Подними Redis с `maxmemory 20mb` и по очереди включи `noeviction`, `allkeys-lru`, `allkeys-lfu`, `volatile-ttl`. Залей ключи генератором и посмотри, что вытесняется. Вывод: ключи идемпотентности и локи вытеснять нельзя.

  **Готово, когда:** в compose два Redis: критичный (`noeviction`) и кэш (`allkeys-lru`); результаты опыта записаны в `docs/redis-eviction.md`.

  **Темы:** Redis: eviction policies

- [ ] **1.6 Distributed lock на счёт**

  `SET lock:account:{id} {uuid} NX PX 10000`, разблокировка только владельцем через Lua-скрипт, retry с backoff. Разбери слабые места: пауза GC, дрейф часов, failover. Защита от них: fencing token (version-колонка в Postgres, optimistic lock). Сравни со своей реализацией на Redisson `RLock`.

  **Готово, когда:** тест: 50 параллельных платежей с одного счёта, баланс не уходит в минус, проводки корректны.

  **Темы:** Redis: distributed lock

- [ ] **1.7 Spring AOP: аспекты вместо boilerplate**

  Аннотации `@Idempotent`, `@AuditLog`, `@WithAccountLock` и аспекты на `@Around`. Разберись в pointcut-выражениях, порядке через `@Order`, JDK-прокси против CGLIB, и в ловушке self-invocation (вызов метода внутри того же бина обходит аспект).

  **Готово, когда:** идемпотентность и блокировка вынесены из контроллера в аспекты; есть тест, который воспроизводит и чинит self-invocation.

  **Темы:** Spring AOP

### Материалы

- Flyway: https://flywaydb.org/
- RFC 9457, Problem Details for HTTP APIs (заменил RFC 7807): https://datatracker.ietf.org/doc/html/rfc9457
- Stripe, Designing robust and predictable APIs with idempotency: https://stripe.com/blog/idempotency
- Redis, команда `SET` (опции NX, EX, PX): https://redis.io/docs/latest/commands/set/
- Redis, key eviction: https://redis.io/docs/latest/develop/reference/eviction/
- Martin Kleppmann, How to do distributed locking (fencing token, критика Redlock): https://martin.kleppmann.com/2016/02/08/how-to-do-distributed-locking.html
- Spring Framework, AOP: https://docs.spring.io/spring-framework/reference/core/aop.html
- Книга: Martin Kleppmann, «Designing Data-Intensive Applications» — главы про транзакции и распределённые системы.

---

## Фаза 2. Kafka: событийная цепочка

Самая насыщенная фаза: схемы, группы, rebalancing, exactly-once и тесты на Testcontainers.

- [ ] **2.1 Avro-схемы событий в common**

  `PaymentCreated`, `PaymentValidated`, `PaymentCompleted`, `PaymentFailed`. Подключи avro-плагин, который генерирует классы при сборке.

  **Готово, когда:** модули используют сгенерированные классы из `common`.

  **Темы:** Kafka: Schema Registry (Avro/Protobuf)

- [ ] **2.2 Schema Registry и эволюция схем**

  Confluent Avro serializer, subject naming strategy, режим совместимости BACKWARD. Упражнение: добавь optional-поле с default (пройдёт), затем удали обязательное (registry отклонит). Один тип события сделай ещё и в Protobuf и сравни размер, эволюцию и инструменты.

  **Готово, когда:** есть заметка Avro против Protobuf; несовместимая схема реально отвергается при публикации.

  **Темы:** Kafka: Schema Registry (Avro/Protobuf)

- [ ] **2.3 Идемпотентный producer**

  `enable.idempotence=true`, `acks=all`, `max.in.flight.requests.per.connection ≤ 5`. Пойми роль producer id и sequence number. Воспроизведи дубли с выключенной идемпотентностью, искусственно оборвав сеть (Toxiproxy или пауза контейнера).

  **Готово, когда:** эксперимент зафиксирован: без идемпотентности дубли есть, с ней нет.

  **Темы:** Kafka: exactly-once (idempotent producer + транзакции)

- [ ] **2.4 Consumer groups и партиционирование**

  Топик с 6 партициями, ключ сообщения `accountId` (порядок событий по счёту). Запусти 3 инстанса orchestrator и посмотри в Kafka UI, как партиции распределились, и что такое lag.

  **Готово, когда:** можешь объяснить, почему инстансов больше, чем партиций, не ускорит обработку.

  **Темы:** Kafka: consumer groups + rebalancing

- [ ] **2.5 Rebalancing**

  Убей и добавь инстанс, наблюдай rebalance. Сравни eager (Range) и `CooperativeStickyAssignor`, включи static membership (`group.instance.id`). Воспроизведи ложный rebalance медленным обработчиком (`max.poll.interval.ms`, `session.timeout.ms`). Добавь `ConsumerRebalanceListener`.

  **Готово, когда:** в `docs/kafka-rebalance.md` описаны наблюдения: что происходит с обработкой во время rebalance в обоих режимах.

  **Темы:** Kafka: consumer groups + rebalancing

- [ ] **2.6 Ошибки консьюмера: retry и DLT**

  `DefaultErrorHandler` с `ExponentialBackOff`, `@RetryableTopic` или `DeadLetterPublishingRecoverer`. Научись отличать retryable от non-retryable исключений и справляться с poison pill.

  **Готово, когда:** битое сообщение попадает в DLT, консьюмер не застревает на нём.

  **Темы:** Kafka: consumer groups + rebalancing

- [ ] **2.7 Транзакции Kafka и Transactional Outbox**

  `transactional.id`, цикл consume-process-produce в одной транзакции (`sendOffsetsToTransaction`), `isolation.level=read_committed` у читателей. Граница EOS: только внутри Kafka, база в неё не входит. Поэтому: Transactional Outbox (событие пишется в таблицу в одной транзакции с ledger, relay публикует в Kafka) плюс идемпотентный consumer с таблицей `processed_events`.

  **Готово, когда:** `kill -9` посреди обработки не даёт дублей ни в выходном топике, ни в ledger.

  **Темы:** Kafka: exactly-once (idempotent producer + транзакции)

- [ ] **2.8 Testcontainers для Kafka**

  `KafkaContainer` плюс `GenericContainer` для Schema Registry, `@ServiceConnection` (Boot 3.1+), Awaitility для ожидания. Подумай про переиспользование контейнеров между тестами (singleton-паттерн, `reuse`).

  **Готово, когда:** тест: создаём платёж и ждём `payment.completed`. Работает без запущенного docker-compose.

  **Темы:** Kafka: Testcontainers в тестах

### Материалы

- Apache Kafka, документация (design, producer/consumer configs): https://kafka.apache.org/documentation/
- Spring for Apache Kafka: https://docs.spring.io/spring-kafka/reference/
- Confluent, Schema Registry: https://docs.confluent.io/platform/current/schema-registry/index.html
- Confluent, schema evolution and compatibility: https://docs.confluent.io/platform/current/schema-registry/fundamentals/schema-evolution.html
- Confluent, Exactly-once semantics are possible: https://www.confluent.io/blog/exactly-once-semantics-are-possible-heres-how-apache-kafka-does-it/
- Confluent, cooperative rebalancing: https://www.confluent.io/blog/cooperative-rebalancing-in-kafka-streams-consumer-ksqldb/
- Transactional Outbox: https://microservices.io/patterns/data/transactional-outbox.html
- Toxiproxy: https://github.com/Shopify/toxiproxy
- Testcontainers, Kafka module: https://java.testcontainers.org/modules/kafka/
- Spring Boot, Testcontainers (`@ServiceConnection`): https://docs.spring.io/spring-boot/reference/testing/testcontainers.html
- Книга: «Kafka: The Definitive Guide» (2-е издание) — главы про producer, consumer, exactly-once.

---

## Фаза 3. Эмулятор банка и Resilience4j

Внешний мир ненадёжен. Строишь симулятор, который ломается по команде, и защищаешь от него оркестратор.

- [ ] **3.1 bank-simulator**

  `POST /bank/transfers` и admin API для режимов: `failureRate`, `latencyMs`, режим OK / TIMEOUT / DOWN / DUPLICATE_CALLBACK. Результат может приходить асинхронным callback.

  **Готово, когда:** поведением банка можно управлять на лету без перезапуска.

- [ ] **3.2 Retry, backoff и jitter**

  Ретраить можно только идемпотентные вызовы, поэтому передавай банку свой `Idempotency-Key`. Настрой `retryExceptions` и `ignoreExceptions`, экспоненциальный backoff с jitter.

  **Готово, когда:** при 30% ошибок банка платежи доходят до COMPLETED без дублей списаний.

  **Темы:** Resilience4j

- [ ] **3.3 CircuitBreaker**

  Sliding window (COUNT и TIME_BASED), `failureRateThreshold`, `slowCallDurationThreshold`, `waitDurationInOpenState`, half-open. Fallback переводит платёж в PENDING_RETRY, а не теряет его.

  **Готово, когда:** при режиме DOWN breaker открывается, запросы к банку прекращаются, после восстановления он закрывается сам.

  **Темы:** Resilience4j

- [ ] **3.4 TimeLimiter, Bulkhead, RateLimiter**

  Семафорный и thread-pool bulkhead, лимит запросов к банку. Выясни порядок вложенности декораторов (Retry снаружи, затем CircuitBreaker, RateLimiter, TimeLimiter, Bulkhead) и как он задаётся для аспектов.

  **Готово, когда:** под нагрузкой лишние запросы отсекаются, а оркестратор не исчерпывает пул потоков.

  **Темы:** Resilience4j

- [ ] **3.5 State machine платежа**

  CREATED → VALIDATED → RESERVED → SENT → COMPLETED / FAILED / PENDING_RETRY. Начни с enum и таблицы допустимых переходов (Spring Statemachine можно взять позже). Недопустимый переход — исключение. При FAILED компенсация: освободить резерв.

  **Готово, когда:** тесты покрывают все допустимые и ключевые недопустимые переходы.

- [ ] **3.6 События Resilience4j в метрики**

  Подпишись на `getEventPublisher()` у breaker и retry, подключи `resilience4j-micrometer`.

  **Готово, когда:** в Prometheus виден state breaker и счётчики вызовов (успех, ошибка, отклонён).

  **Темы:** Resilience4j, Micrometer: custom metrics

### Материалы

- Resilience4j, документация: https://resilience4j.readme.io/docs
- AWS Architecture Blog, Exponential Backoff and Jitter: https://aws.amazon.com/blogs/architecture/exponential-backoff-and-jitter/
- Martin Fowler, CircuitBreaker: https://martinfowler.com/bliki/CircuitBreaker.html
- Saga (компенсации): https://microservices.io/patterns/data/saga.html
- Книга: Michael Nygard, «Release It!» — паттерны устойчивости (timeout, circuit breaker, bulkhead).

---

## Фаза 4. Security: OAuth2/JWT, RBAC, CORS/CSRF

Аутентификация через Keycloak, роли и защита на уровне методов. Делай после того, как API уже работает.

- [ ] **4.1 Keycloak: realm, клиенты, роли**

  Realm `payments`. Клиенты: `frontend` (public, Authorization Code + PKCE), `payment-api` (resource server), `orchestrator` (confidential, client credentials). Роли CUSTOMER, OPERATOR, ADMIN и тестовые пользователи. Экспортируй realm в JSON в репозиторий.

  **Готово, когда:** `docker compose up` поднимает Keycloak с готовым realm и пользователями.

  **Темы:** OAuth2 / JWT

- [ ] **4.2 Resource server на JWT**

  `spring-boot-starter-oauth2-resource-server`, `issuer-uri`, свой `JwtAuthenticationConverter` (роли из `realm_access.roles` в `ROLE_*`), проверка `aud`.

  **Готово, когда:** запрос с валидным токеном проходит, без токена даёт 401, с токеном другой роли 403.

  **Темы:** OAuth2 / JWT

- [ ] **4.3 Разобрать JWT руками**

  Header, payload, signature, JWKS, `kid`, `exp`/`nbf`/`iss`/`aud`. Почему access token короткоживущий, зачем refresh token, что нельзя класть в токен.

  **Готово, когда:** тесты на просроченный и подделанный токен возвращают 401; есть заметка про то, как работает ротация ключей.

  **Темы:** OAuth2 / JWT

- [ ] **4.4 RBAC в SecurityFilterChain**

  Stateless-сессии, `requestMatchers` по ролям. CUSTOMER видит только свои платежи, OPERATOR видит все и может перезапускать, ADMIN управляет симулятором.

  **Готово, когда:** матрица «роль × эндпоинт» описана в README и покрыта тестами.

  **Темы:** Security: RBAC

- [ ] **4.5 Method security**

  `@EnableMethodSecurity`, `@PreAuthorize` с SpEL и бином-проверкой (`@accountAccess.isOwner(#accountId, authentication)`), `@PostAuthorize` по `returnObject`. Тесты с `jwt()` post-processor.

  **Готово, когда:** клиент не может прочитать чужой платёж даже по прямому id; тесты это доказывают.

  **Темы:** Security: method security

- [ ] **4.6 Service-to-service: client credentials**

  Оркестратор ходит в ledger и банк со своим токеном: `OAuth2AuthorizedClientManager` и `WebClient`/`RestClient`-фильтр.

  **Готово, когда:** внутренние вызовы идут с сервисным токеном; токен кэшируется и обновляется сам.

  **Темы:** OAuth2 / JWT

- [ ] **4.7 CORS**

  `CorsConfigurationSource`: только origin фронта, `allowedHeaders` с `Idempotency-Key` и `Authorization`, `exposedHeaders`, preflight. Сломай конфиг нарочно и прочитай ошибку в консоли браузера.

  **Готово, когда:** фронт ходит в API с другого origin; чужой origin получает отказ.

  **Темы:** Security: CORS / CSRF

- [ ] **4.8 CSRF: когда нужен, а когда нет**

  Для stateless Bearer API CSRF отключают, потому что браузер не подставляет заголовок `Authorization` сам. Но если появляется cookie-сессия (например, BFF для админки), он обязателен. Включи `CookieCsrfTokenRepository` в эксперименте и оформи решение как ADR.

  **Готово, когда:** в `docs/adr/` лежит решение с обоснованием, оба варианта проверены тестами.

  **Темы:** Security: CORS / CSRF

### Материалы

- Keycloak, документация: https://www.keycloak.org/documentation
- Spring Security, OAuth2 Resource Server (JWT): https://docs.spring.io/spring-security/reference/servlet/oauth2/resource-server/jwt.html
- Spring Security, method security: https://docs.spring.io/spring-security/reference/servlet/authorization/method-security.html
- Spring Security, OAuth2 client (client credentials): https://docs.spring.io/spring-security/reference/servlet/oauth2/client/index.html
- Spring Security, CORS: https://docs.spring.io/spring-security/reference/servlet/integrations/cors.html
- Spring Security, CSRF: https://docs.spring.io/spring-security/reference/servlet/exploits/csrf.html
- RFC 7519, JSON Web Token: https://datatracker.ietf.org/doc/html/rfc7519
- Отладчик JWT: https://jwt.io/
- MDN, CORS: https://developer.mozilla.org/en-US/docs/Web/HTTP/CORS
- ADR, шаблоны и примеры: https://adr.github.io/

---

## Фаза 5. WebFlux: notification-service

Реактивный сервис, который стримит статусы платежей на UI. Основной учебный полигон для WebFlux.

- [ ] **5.1 SSE-стрим статусов**

  `GET /notifications/stream` возвращает `Flux<ServerSentEvent>`. Внутри `Sinks.Many` (multicast), фильтрация по `userId` из JWT.

  **Готово, когда:** два пользователя подключены одновременно, каждый видит только свои события.

  **Темы:** WebFlux

- [ ] **5.2 Reactor Kafka**

  `KafkaReceiver` превращает топик в `Flux`. Разберись с backpressure, `publishOn` против `subscribeOn`, и подключи BlockHound, чтобы ловить блокирующие вызовы в event loop.

  **Готово, когда:** BlockHound не находит блокировок, сервис держит поток событий без роста памяти.

  **Темы:** WebFlux

- [ ] **5.3 WebClient: обогащение событий**

  Запрос в payment-api за деталями платежа: таймауты, `retryWhen` с backoff, параллельные вызовы через `flatMap` с ограничением concurrency, `zip`.

  **Готово, когда:** при медленном payment-api стрим не останавливается, ошибки обрабатываются без обрыва потока.

  **Темы:** WebFlux

- [ ] **5.4 Security в WebFlux**

  `SecurityWebFilterChain`, `ReactiveJwtDecoder`, `@EnableReactiveMethodSecurity`. Нюанс SSE: браузерный `EventSource` не умеет заголовки, поэтому используй fetch-based SSE или короткоживущий ticket.

  **Готово, когда:** стрим доступен только с валидным токеном, выбранный способ передачи токена описан.

  **Темы:** WebFlux, OAuth2 / JWT

- [ ] **5.5 Тесты реактивного кода**

  `WebTestClient`, `StepVerifier`, виртуальное время (`withVirtualTime`) для проверки таймаутов и retry без реального ожидания.

  **Готово, когда:** сервис покрыт тестами, ни один не использует `Thread.sleep`.

  **Темы:** WebFlux

### Материалы

- Spring Framework, WebFlux: https://docs.spring.io/spring-framework/reference/web/webflux.html
- Project Reactor, reference guide (операторы, backpressure, тестирование): https://projectreactor.io/docs/core/release/reference/
- Reactor Kafka: https://projectreactor.io/docs/kafka/release/reference/
- BlockHound: https://github.com/reactor/BlockHound
- Spring Security, reactive: https://docs.spring.io/spring-security/reference/reactive/index.html
- MDN, Server-sent events: https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events

---

## Фаза 6. Observability: Actuator и Micrometer

Сделай систему наблюдаемой: свои метрики, свой endpoint, дашборд, по которому видно сбои.

- [ ] **6.1 Настройка Actuator**

  Открой `health`, `info`, `prometheus`, `metrics`. Вынеси на отдельный `management.server.port`, закрой доступ, настрой health groups liveness и readiness.

  **Готово, когда:** Prometheus собирает метрики со всех сервисов, readiness учитывает зависимости.

  **Темы:** Spring Boot: custom Actuator endpoints

- [ ] **6.2 Кастомные HealthIndicator**

  Проверки доступности bank-simulator, Redis и Kafka. В WebFlux-сервисе используй `ReactiveHealthIndicator`.

  **Готово, когда:** падение Redis переводит readiness в DOWN, детали видны в `/actuator/health`.

  **Темы:** Spring Boot: custom Actuator endpoints

- [ ] **6.3 Свой Actuator endpoint**

  `@Endpoint(id = "payments")`: `@ReadOperation` отдаёт статистику по статусам и топ ошибок, `@WriteOperation` ставит оркестратор на паузу, `@Selector` выбирает срез. Выясни, чем `@Endpoint` отличается от `@WebEndpoint`.

  **Готово, когда:** `GET /actuator/payments` возвращает статистику, пауза работает и защищена ролью ADMIN.

  **Темы:** Spring Boot: custom Actuator endpoints

- [ ] **6.4 Кастомные метрики Micrometer**

  `Counter` payments_total с тегами status и channel, `Timer` payment_processing_seconds с гистограммой, `Gauge` размера очереди PENDING_RETRY, `DistributionSummary` по суммам. Оформи через `MeterBinder`. Следи за cardinality: `accountId` в теги не класть.

  **Готово, когда:** все четыре типа метрик видны в Prometheus и осмысленно размечены.

  **Темы:** Micrometer: custom metrics

- [ ] **6.5 Метрики и трассировка через AOP**

  `@Timed` с `TimedAspect`, затем Observation API (`@Observed`, `ObservationRegistry`): одна обёртка даёт и метрику, и span.

  **Готово, когда:** метод помечен аннотацией, метрика появляется без ручного кода.

  **Темы:** Micrometer: custom metrics, Spring AOP

- [ ] **6.6 Дашборд Grafana**

  RPS, p95 latency, error rate, состояние circuit breaker, Kafka consumer lag, Redis hit ratio. Экспортируй JSON в `deploy/grafana` и добавь алерт на открытый breaker.

  **Готово, когда:** дашборд поднимается вместе с compose; при режиме DOWN в симуляторе на нём видно причину.

  **Темы:** Micrometer: custom metrics

- [ ] **6.7 (опционально) Трассировка**

  Micrometer Tracing и OpenTelemetry, `traceId` через заголовки Kafka, Tempo или Jaeger.

  **Готово, когда:** один платёж виден сквозным трейсом через все сервисы.

### Материалы

- Spring Boot, Actuator endpoints (health groups, свои endpoint): https://docs.spring.io/spring-boot/reference/actuator/endpoints.html
- Spring Boot, Actuator metrics: https://docs.spring.io/spring-boot/reference/actuator/metrics.html
- Spring Boot, Actuator observability: https://docs.spring.io/spring-boot/reference/actuator/observability.html
- Micrometer, документация: https://docs.micrometer.io/micrometer/reference/
- Prometheus: https://prometheus.io/docs/
- Grafana: https://grafana.com/docs/grafana/latest/
- OpenTelemetry: https://opentelemetry.io/docs/

---

## Фаза 7. UI

Фронт, который показывает всё сделанное. Делай минимально, но наглядно: каждая страница демонстрирует одну технологию.

- [ ] **7.1 Каркас и логин через Keycloak**

  React или Vue на Vite, `oidc-client-ts` или `keycloak-js`, Authorization Code + PKCE, автоматическое обновление токена.

  **Готово, когда:** вход работает, роль пользователя определяет, что он видит.

  **Темы:** OAuth2 / JWT

- [ ] **7.2 Форма платежа и кнопка «Отправить дважды»**

  Вторая кнопка шлёт тот же `Idempotency-Key`. UI показывает, что второй ответ — тот же платёж, а не новый.

  **Готово, когда:** двойной клик наглядно создаёт ровно один платёж.

  **Темы:** Redis: TTL-стратегии

- [ ] **7.3 Список платежей с live-статусом**

  Подписка на SSE из notification-service: статус меняется на странице без перезагрузки.

  **Готово, когда:** платёж проходит CREATED → COMPLETED прямо на глазах.

  **Темы:** WebFlux

- [ ] **7.4 Таймлайн платежа**

  Страница платежа показывает цепочку событий из audit-service: когда, что и кем произошло.

  **Готово, когда:** видно каждый переход state machine с временем.

- [ ] **7.5 Панель симулятора для ADMIN**

  Ползунки «% ошибок», «задержка», выключатель «банк упал». В UI панель скрыта для остальных ролей, и это дублируется защитой на бэкенде.

  **Готово, когда:** меняешь режим банка и видишь на дашборде, как открывается circuit breaker.

  **Темы:** Security: RBAC

- [ ] **7.6 Страница «Система»**

  Ссылки на Grafana и Kafka UI, статусы health и breaker, кнопка «сгенерировать N платежей» для нагрузки.

  **Готово, когда:** с одной страницы можно запустить нагрузку и посмотреть, как система реагирует.

### Материалы

- Vite: https://vite.dev/guide/
- React: https://react.dev/learn
- Vue: https://vuejs.org/guide/introduction.html
- oidc-client-ts: https://github.com/authts/oidc-client-ts
- MDN, Using server-sent events: https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events/Using_server-sent_events

---

## Фаза 8. Тесты, нагрузка, деплой

Закрепляешь результат: автоматические тесты, эксперименты на поломках и оформление для показа.

- [ ] **8.1 Сквозные тесты на Testcontainers**

  Postgres, Kafka, Schema Registry, Redis (и Keycloak) в одном тестовом окружении. Сценарий от HTTP-запроса до события в выходном топике.

  **Готово, когда:** `./gradlew test` проходит на чистой машине только с Docker.

  **Темы:** Kafka: Testcontainers в тестах

- [ ] **8.2 Chaos-эксперименты**

  Убей consumer через `kill -9`, переведи банк в DOWN, перезапусти Redis, поставь Kafka-брокер на паузу. Для каждого сценария запиши ожидаемое и фактическое поведение.

  **Готово, когда:** `docs/chaos.md` с результатами и найденными проблемами.

  **Темы:** Kafka: exactly-once (idempotent producer + транзакции), Resilience4j

- [ ] **8.3 Нагрузочный тест**

  k6 или Gatling, цель 300–500 RPS. Найди узкое место по метрикам и дашборду, исправь, замерь снова.

  **Готово, когда:** есть «до/после» с графиками и выводом о том, что было узким местом.

  **Темы:** Micrometer: custom metrics

- [ ] **8.4 Dockerfile и CI**

  Layered jars или buildpacks, GitHub Actions: сборка, тесты с Testcontainers, публикация образов.

  **Готово, когда:** каждый пуш проходит CI, образы собираются.

- [ ] **8.5 (опционально) Kubernetes**

  Deployments, probes из Actuator, ConfigMap и Secret, HPA. Достаточно minikube или kind.

  **Готово, когда:** вся система запускается в кластере одной командой.

  **Темы:** Spring Boot: custom Actuator endpoints

- [ ] **8.6 README, ADR и диаграмма**

  Архитектурная схема, список принятых решений (ADR), инструкция запуска, GIF или скриншоты с демо.

  **Готово, когда:** незнакомый человек поднимает проект по README за 10 минут.

### Материалы

- Testcontainers for Java: https://java.testcontainers.org/
- k6: https://grafana.com/docs/k6/latest/
- Gatling: https://docs.gatling.io/
- Spring Boot, efficient container images (layered jars): https://docs.spring.io/spring-boot/reference/packaging/container-images/efficient-images.html
- GitHub Actions: https://docs.github.com/actions
- Kubernetes, основы: https://kubernetes.io/docs/concepts/
- kind: https://kind.sigs.k8s.io/
- Principles of Chaos Engineering: https://principlesofchaos.org/

---

## Финал. Демо-сценарии

Четыре сценария, которыми проект показывают на собеседовании. Каждый должен воспроизводиться по кнопке.

- [ ] **9.1 Двойной клик по оплате**

  Два одинаковых запроса с одним ключом. Результат: один платёж, один набор проводок, одинаковый ответ.

  **Готово, когда:** сценарий воспроизводится из UI и описан в README.

  **Темы:** Redis: TTL-стратегии

- [ ] **9.2 Параллельные платежи с одного счёта**

  Много одновременных запросов на один счёт. Результат: баланс не отрицательный, порядок событий сохранён.

  **Готово, когда:** сценарий запускается кнопкой нагрузки, итог виден в UI.

  **Темы:** Redis: distributed lock

- [ ] **9.3 Банк недоступен**

  Режим DOWN в симуляторе. Результат: breaker открылся, платежи в PENDING_RETRY, после восстановления доходят до COMPLETED.

  **Готово, когда:** все три стадии видны в UI и на дашборде Grafana.

  **Темы:** Resilience4j

- [ ] **9.4 Падение consumer'а**

  Убей инстанс оркестратора во время обработки. Результат: rebalance, события доиграны, дублей нет.

  **Готово, когда:** в Kafka UI виден rebalance, в ledger нет дублей.

  **Темы:** Kafka: consumer groups + rebalancing, Kafka: exactly-once (idempotent producer + транзакции)
