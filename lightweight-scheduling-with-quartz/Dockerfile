FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /src
COPY pom.xml .
RUN mvn -q -B dependency:go-offline
COPY src src
# Runs the tests too: a job class of the wrong kind stops the build here.
RUN mvn -q -B package

FROM eclipse-temurin:21-jre
COPY --from=build /src/target/light-scheduler-1.jar /app.jar
CMD ["java", "-XX:TieredStopAtLevel=1", "-Xmx256m", "-jar", "/app.jar"]
