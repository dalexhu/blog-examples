FROM maven:3.9-eclipse-temurin-21
WORKDIR /app
COPY pom.xml ./
RUN mvn -q -B dependency:copy-dependencies -DoutputDirectory=lib
COPY src src
COPY module module
# The module is a jar of its own, with its own application.yml.
RUN mvn -q -B compile && jar cf lib/mail-module.jar -C module .
COPY demo.sh ./
CMD ["bash", "demo.sh"]
