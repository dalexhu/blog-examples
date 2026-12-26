FROM node:22-alpine
RUN apk add --no-cache git bash && git config --global user.name demo && git config --global user.email demo@example.com \
  && git config --global init.defaultBranch main && git config --global advice.detachedHead false
ARG project
WORKDIR /app
COPY ${project}/package.json ${project}/package-lock.json ./
RUN npm ci --ignore-scripts --no-audit --no-fund
COPY ${project}/ ./
CMD ["bash", "demo.sh"]
