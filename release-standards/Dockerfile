FROM node:24-alpine
RUN apk add -q --no-cache bash git docker-cli && npm install -g --silent eslint@10
WORKDIR /demo
COPY check-release.sh demo.sh ./
CMD ["bash", "demo.sh"]
