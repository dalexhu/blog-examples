FROM maven:3.9-eclipse-temurin-21
WORKDIR /app
COPY pom.xml ./
COPY src src
# Downloads everything, and proves that both sets of tests pass on the correct code.
RUN mvn -q -B test -Dtest='AsWrittenTest,ChangedTest' >/tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }
COPY demo.sh ./
CMD ["bash", "demo.sh"]
