# Etapa 1: compilar la aplicación
FROM --platform=$BUILDPLATFORM eclipse-temurin:25-jdk AS build
WORKDIR /src
COPY mvnw pom.xml ./
COPY .mvn .mvn
COPY src src
RUN --mount=type=cache,target=/root/.m2 \
    ./mvnw package -DskipTests
RUN java -Djarmode=tools -jar target/*.jar \
    extract --layers --destination extraido

# Etapa 2: la imagen que se ejecuta
FROM eclipse-temurin:25-jre
ARG SOURCE_DATE_EPOCH
RUN groupadd --gid 1001 app \
 && useradd --uid 1001 --gid app --no-create-home app
WORKDIR /app
COPY --from=build /src/extraido/dependencies/ ./
COPY --from=build /src/extraido/spring-boot-loader/ ./
COPY --from=build /src/extraido/snapshot-dependencies/ ./
COPY --from=build /src/extraido/application/ ./
USER 1001
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "catalogo-0.0.1-SNAPSHOT.jar"]
