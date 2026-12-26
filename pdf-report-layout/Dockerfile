FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /build
COPY pom.xml *.java ./
RUN mvn -q -B dependency:copy-dependencies -DoutputDirectory=/app/lib && javac -cp '/app/lib/*' -d /app/classes *.java

FROM eclipse-temurin:21-jre-alpine
RUN apk add -q --no-cache poppler-utils python3 py3-pip nodejs && pip install -q --break-system-packages --root-user-action=ignore pdfplumber==0.11.7
COPY --from=build /app /app
COPY . /app/
WORKDIR /app
CMD ["sh", "inside.sh"]
