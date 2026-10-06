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

Freshly generated Spring Boot skeleton (single `init` commit). Only the application entry point and a context-load test exist; there is no domain code, web layer, persistence, or README yet. Update this file as architecture emerges.

## Planned architecture

Roadmap: `docs/ROADMAP.md` (phases 0–9, with learning materials per phase), exported from https://claude.ai/artifact/HQAFg5qw5jVuovaxZiTmyr.

Gradle multi-project build inside this one repository. The roadmap (task 0.1) lists these modules: `common`, `payment-api`, `orchestrator`, `ledger-service`, `bank-simulator`, `notification-service`, `audit-service`. Per the roadmap they are separately runnable services (several instances of `orchestrator`, WebFlux in `notification-service`, service-to-service OAuth2 client credentials), with `common` as a shared library module. Not implemented yet — the build is still single-module.

## Stack

- Java 25 (Gradle toolchain), Spring Boot 4.1.1, Gradle 9.8.0 wrapper with Kotlin DSL
- Single-module build; root project name `payment-platform`, group `balako`, base package `balako.paymentplatform`
- Only `spring-boot-starter` is on the classpath — no web, data, security, or validation starters. Add the relevant starter to `build.gradle.kts` before using those APIs.
- No lint, formatting, or static-analysis plugin is configured in the build.

## Commands

The shell is PowerShell on Windows; use `.\gradlew.bat` (or `./gradlew` from Git Bash). The project path contains a space (`payment platform`), so quote it when passing it as an argument.

```powershell
.\gradlew.bat build                 # compile + test + assemble jar
.\gradlew.bat bootRun               # run the application (devtools is on the development classpath)
.\gradlew.bat test                  # run all tests (JUnit 5 platform)
.\gradlew.bat test --tests "balako.paymentplatform.PaymentPlatformApplicationTests"              # single test class
.\gradlew.bat test --tests "balako.paymentplatform.PaymentPlatformApplicationTests.contextLoads" # single test method
.\gradlew.bat clean
```

## Notes

- `spring.application.name` is `payment platform` (with a space) while the Gradle project name is `payment-platform`; keep that in mind if the application name is later used for service discovery, metrics tags, or config lookups.
- Configuration lives in `src/main/resources/application.properties` (properties format, not YAML).
