FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /src
COPY pom.xml .
RUN mvn -q -B dependency:copy-dependencies -DoutputDirectory=/out/lib -DincludeScope=runtime
# Quartz ships its table script inside its own jar.
RUN cd /out && jar xf lib/quartz-2*.jar org/quartz/impl/jdbcjobstore/tables_postgres.sql
COPY src src
RUN mvn -q -B compile && cp -r target/classes /out/classes

FROM eclipse-temurin:21-jre
COPY --from=build /out /app
# Classes and libraries stay separate, so that run.sh can take one class away to play an old version.
CMD ["java", "-XX:TieredStopAtLevel=1", "-Xmx192m", "-cp", "/app/classes:/app/lib/*", "example.jobs.App"]
