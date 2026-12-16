FROM node:24-alpine
WORKDIR /app
COPY package.json app.js ./
ARG APP_VERSION=local
ENV APP_VERSION=$APP_VERSION
USER node
EXPOSE 3000
CMD ["node", "app.js"]
