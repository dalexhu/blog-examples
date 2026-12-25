FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /build
COPY pom.xml *.java ./
RUN mvn -q -B dependency:copy-dependencies -DoutputDirectory=/app/lib && javac -cp '/app/lib/*' -d /app/classes *.java

FROM eclipse-temurin:21-jre-alpine
# poppler-utils reads the PDF back; the color font is what a system usually has for emoji
RUN apk add -q --no-cache poppler-utils font-dejavu font-noto-emoji
COPY --from=build /app /app
COPY fonts /app/fonts
RUN cp $(find /usr/share/fonts -name DejaVuSans.ttf -o -name NotoColorEmoji.ttf) /app/fonts/
# Noto Emoji: the same symbols as black outlines, from an npm package of Google Fonts (OFL)
RUN wget -q -O /tmp/f.tgz https://registry.npmjs.org/@expo-google-fonts/noto-emoji/-/noto-emoji-0.4.8.tgz \
 && echo "a4c8de9ad9282d50b26dc9f01b27a5b0fca065190a6e431a0f20123d817eceda  /tmp/f.tgz" | sha256sum -c >/dev/null \
 && tar xzf /tmp/f.tgz -C /tmp && cp /tmp/package/400Regular/NotoEmoji_400Regular.ttf /app/fonts/NotoEmoji.ttf
COPY inside.sh /app/
CMD ["sh", "/app/inside.sh"]
