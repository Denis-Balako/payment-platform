# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Режим работы: учебный проект

Это учебный проект. Я учусь, поэтому:
- Не пиши код для задач из `docs/ROADMAP.md`, если я явно не попросил.
- По умолчанию объясняй и задавай наводящие вопросы.
- На ревью указывай на проблему и место, но не присылай готовое исправление.
- Если я застрял больше 30 минут, дай подсказку на один шаг, а не решение.
- Boilerplate (DTO, конфиги, CI) можно писать целиком.

Эти правила важнее привычки сразу выдавать готовое решение.

## Project state

Payment processing platform without real money: own ledger, bank simulator and the infrastructure around them. Roadmap: `docs/ROADMAP.md` (phases 0–9, with learning materials per phase), exported from https://claude.ai/artifact/HQAFg5qw5jVuovaxZiTmyr. Task checkboxes in that file show progress.

Tasks 0.1 (multi-module build + CI) and 0.2 (docker-compose infrastructure) are done. Every service is still an empty Spring Boot skeleton: an application class and a context-load test. There is no domain code, web layer, persistence, or README yet, and the services are not in docker-compose. Update this file as architecture emerges.

## Stack

- Java 25 (Gradle toolchain), Spring Boot 4.1.1, Gradle 9.8.0 wrapper with Kotlin DSL
- Group `balako`, version `0.0.1-SNAPSHOT`, root project name `payment-platform`
- Only `spring-boot-starter` is on the service classpath — no web, data, security, or validation starters. Add the relevant starter before using those APIs.
- No lint, formatting, or static-analysis plugin is configured in the build.

## Build structure

Gradle multi-project build. The root project has no `build.gradle.kts` and no sources; it only aggregates the modules listed in `settings.gradle.kts`.

| Module | Kind | Convention plugin | Base package |
|---|---|---|---|
| `common` | library | `java-common-conventions` | none yet (no Java sources) |
| `payment-api` | service | `spring-boot-service-conventions` | `balako.paymentapi` |
| `orchestrator` | service | `spring-boot-service-conventions` | `balako.orchestrator` |
| `ledger-service` | service | `spring-boot-service-conventions` | `balako.ledgerservice` |
| `bank-simulator` | service | `spring-boot-service-conventions` | `balako.banksimulator` |
| `notification-service` | service | `spring-boot-service-conventions` | `balako.notificationservice` |
| `audit-service` | service | `spring-boot-service-conventions` | `balako.auditservice` |

The services are separately runnable applications, not parts of one jar (the roadmap needs several `orchestrator` instances, WebFlux in `notification-service`, and service-to-service OAuth2).

Shared build logic lives in `buildSrc/src/main/kotlin` as precompiled script plugins:

- `java-common-conventions.gradle.kts` — `java-library`, group/version, `mavenCentral()`, Java 25 toolchain, Spring Boot BOM via `platform(SpringBootPlugin.BOM_COORDINATES)`, `spring-boot-starter-test`, JUnit Platform.
- `spring-boot-service-conventions.gradle.kts` — applies the common conventions plus the `org.springframework.boot` plugin, adds `spring-boot-starter` and devtools.

Module `build.gradle.kts` files only apply one of these plugins; put module-specific dependencies there and anything shared into the convention plugins.

Versions:

- Spring Boot's BOM manages versions of everything it knows about, so those dependencies are declared without a version.
- `gradle/libs.versions.toml` holds the Spring Boot version (used for the Gradle plugin dependency in `buildSrc`) and is the place for versions the BOM does not cover. `buildSrc/settings.gradle.kts` imports this catalog. `libs.*` accessors do not work inside the convention plugins themselves; use plain coordinates there.
- The BOM must be added to every configuration that does not extend `implementation`; `developmentOnly` already has it.

## Commands

The shell is PowerShell on Windows; use `.\gradlew.bat` (or `./gradlew` from Git Bash). The project path contains a space (`payment platform`), so quote it when passing it as an argument.

```powershell
.\gradlew.bat build                       # compile + test + assemble all modules
.\gradlew.bat build --continue            # same, but report failures from every module
.\gradlew.bat projects                    # print the module tree
.\gradlew.bat :payment-api:build          # one module
.\gradlew.bat :payment-api:bootRun        # run one service (devtools is on the development classpath)
.\gradlew.bat test                        # all tests (JUnit 5 platform)
.\gradlew.bat :payment-api:test --tests "balako.paymentapi.PaymentApiApplicationTests"              # single test class
.\gradlew.bat :payment-api:test --tests "balako.paymentapi.PaymentApiApplicationTests.contextLoads" # single test method
.\gradlew.bat clean
```

## Infrastructure (docker-compose)

`docker-compose.yml` (project name `payment-platform`) runs only infrastructure; the Spring services run from the IDE or Gradle on the host. Every container has a healthcheck and `restart: unless-stopped`. Passwords are local-dev placeholders.

| Service | Image | Host port | Notes |
|---|---|---|---|
| `postgres` | `postgres:18` | 5432 | user/password/db `payments`; init scripts in `infra/postgres/init` create the `keycloak` database; data volume is mounted at `/var/lib/postgresql` (Postgres 18 layout) |
| `redis` | `redis:8-alpine` | 6379 | |
| `kafka` | `apache/kafka` | 9092 | single node, KRaft; `localhost:9092` for host apps, `kafka:19092` for containers |
| `schema-registry` | `confluentinc/cp-schema-registry` | 8081 | |
| `kafka-ui` | `redpandadata/console` | 8080 | Redpanda Console; config is passed via env var and written to a file at startup |
| `keycloak` | `keycloak/keycloak` | 8180 (UI), 9000 (health) | `start-dev`, admin `admin`/`admin`, own DB `keycloak` in postgres |
| `prometheus` | `prom/prometheus` | 9090 | config `infra/prometheus/prometheus.yml`; scrapes only itself so far |
| `grafana` | `grafana/grafana` | 3000 | admin `admin`/`admin` |

```powershell
docker compose up -d      # start everything
docker compose ps         # all services should become healthy
docker compose logs --tail 15 <service>
docker compose down -v    # also deletes volumes (all data); needed to re-run postgres init scripts
```

Gotchas:
- Postgres init scripts run only on an empty volume.
- Keycloak creates tables but not schemas, hence the separate database.
- In the Redpanda Console config `schemaRegistry` is a top-level key, not nested under `kafka`.
- `schema-registry` and `kafka-ui` use `depends_on` with `condition: service_healthy`; plain `depends_on` waits only for container start.

`Dockerfile` in the repo root is a multi-stage template for any service: `docker build --build-arg MODULE=payment-api -t payment-api .` (not yet used or tested).

## CI

`.github/workflows/ci.yml` runs `./gradlew build --continue` on pushes to `master` and on pull requests (Ubuntu, Temurin JDK 25) and uploads test reports when the build fails.

## Notes

- No service depends on `common` yet. Add `implementation(project(":common"))` to a service when it first needs shared code.
- The modules share no base package below `balako`, so a service's component scan will not find beans declared in `common`. Expose shared beans through auto-configuration (`AutoConfiguration.imports`, roadmap task 0.4) or set `scanBasePackages` explicitly.
- `common/src/main/resources/application.properties` exists and sets `spring.application.name=common`. Once a service depends on `common`, that file lands on the service's classpath under the same name as the service's own `application.properties`. Remove it or rename it before wiring `common` in.
- Configuration is in each module's `src/main/resources/application.properties` (properties format, not YAML; the roadmap text mentions `.yml`). `spring.application.name` equals the module name.
- A module must not have its own `settings.gradle.kts` or Gradle wrapper: that turns it into a separate build that cannot see `buildSrc`, and IntelliJ then links it as a standalone project.
