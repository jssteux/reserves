# Construction
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /src
COPY pom.xml .
RUN mvn -q dependency:go-offline
COPY src src
RUN mvn -q package -DskipTests

# Exécution
FROM eclipse-temurin:21-jre
WORKDIR /app
COPY --from=build /src/target/reserves-api-*.jar app.jar
# La base H2 est écrite dans /app/data (volume docker).
VOLUME /app/data
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
