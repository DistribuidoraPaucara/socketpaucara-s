# syntax=docker/dockerfile:1

# ---- Etapa 1: instalar solo dependencias de producción ----
# Imágenes base fijadas por digest: cada build usa exactamente la misma base.
# Para actualizar: docker buildx imagetools inspect <tag> y reemplazar el sha256.
FROM node:24-alpine3.25@sha256:c20202e30389495313c0525dea9595a486ff2b09dda6bdf40bf95706e2498a54 AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts && npm cache clean --force

# ---- Etapa 2: imagen final mínima (solo el binario de node, sin npm/yarn) ----
FROM alpine:3.25@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc
# apk upgrade: aplica parches de seguridad publicados después del digest
RUN apk upgrade --no-cache \
    && apk add --no-cache libstdc++ \
    && addgroup -g 1000 node \
    && adduser -u 1000 -G node -s /bin/sh -D node
COPY --from=deps /usr/local/bin/node /usr/local/bin/node

ENV NODE_ENV=production
WORKDIR /app

# Dependencias de producción (sin nodemon ni devDependencies)
COPY --from=deps --chown=node:node /app/node_modules ./node_modules

# Solo lo que la app necesita para correr
COPY --chown=node:node package.json server.js ./
COPY --chown=node:node src ./src
COPY --chown=node:node public ./public

# No correr como root
USER node

# Puerto por defecto en Railway (la app usa la variable PORT)
EXPOSE 8080

# node directo (no npm start) para que reciba SIGTERM y se apague limpio
CMD ["node", "server.js"]
