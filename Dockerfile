# Один Dockerfile на все сервисы. Сборка:
#   docker build --build-arg MODULE=payment-api -t payment-api .

FROM eclipse-temurin:25-jdk AS build
ARG MODULE
WORKDIR /workspace
COPY . .
RUN ./gradlew :${MODULE}:bootJar --no-daemon -x test
RUN java -Djarmode=tools -jar ${MODULE}/build/libs/*-SNAPSHOT.jar extract --layers --destination /extracted

FROM eclipse-temurin:25-jre
WORKDIR /app
RUN useradd --system --no-create-home app
USER app
COPY --from=build /extracted/dependencies/ ./
COPY --from=build /extracted/spring-boot-loader/ ./
COPY --from=build /extracted/snapshot-dependencies/ ./
COPY --from=build /extracted/application/ ./
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
