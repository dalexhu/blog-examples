FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /build
COPY pom.xml *.java ./
RUN mvn -q -B dependency:copy-dependencies -DoutputDirectory=/app/lib && javac -cp '/app/lib/*' -d /app/classes *.java

FROM eclipse-temurin:21-jre-alpine
# poppler-utils reads the PDF back; the font package stands for the one you choose
RUN apk add -q --no-cache poppler-utils font-dejavu font-droid-nonlatin
COPY --from=build /app /app
COPY fonts /app/fonts
RUN cp $(find /usr/share/fonts -name DejaVuSans.ttf -o -name DroidSansFallback.ttf) /app/fonts/
COPY inside.sh /app/
CMD ["sh", "/app/inside.sh"]
