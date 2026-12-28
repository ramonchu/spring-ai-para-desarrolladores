# Etapa 1: compilar la aplicación
FROM --platform=$BUILDPLATFORM eclipse-temurin:25.0.5.1_2-jdk@sha256:a3004be8af9de358fb952d3535a3c3475d16d32430b9dff29f91a6fb8f9c8677 AS build
WORKDIR /src
COPY mvnw pom.xml ./
COPY .mvn .mvn
COPY src src
RUN --mount=type=cache,target=/root/.m2 \
    ./mvnw --batch-mode --no-transfer-progress package -DskipTests
RUN java -Djarmode=tools -jar target/*.jar \
    extract --layers --destination extraido

# Etapa 2: la imagen que se ejecuta
FROM eclipse-temurin:25.0.5.1_2-jre@sha256:daac5882d913911e9e6a8636545b89fa774963a97a2f18f57825d288246ff15a
ARG SOURCE_DATE_EPOCH
RUN groupadd --gid 1001 app \
 && useradd --uid 1001 --gid app --no-create-home app
WORKDIR /app
# Los manuales y las políticas que lee la ingesta, del contexto
# «documentos» (docker build --build-context documentos=../../documentos).
COPY --from=documentos manuales documentos/manuales
COPY --from=documentos politicas documentos/politicas
# La carpeta del registro de salidas, del usuario que ejecuta.
RUN mkdir salidas && chown 1001:1001 salidas
COPY --from=build /src/extraido/dependencies/ ./
COPY --from=build /src/extraido/spring-boot-loader/ ./
COPY --from=build /src/extraido/snapshot-dependencies/ ./
COPY --from=build /src/extraido/application/ ./
USER 1001
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "catalogo-0.0.1-SNAPSHOT.jar"]
