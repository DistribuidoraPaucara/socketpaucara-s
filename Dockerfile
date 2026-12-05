# syntax=docker/dockerfile:1

# Imágenes base fijadas por digest: cada build usa exactamente la misma base.
# Para actualizar: docker buildx imagetools inspect <tag> y reemplazar el sha256
# (Dependabot lo hace automáticamente).

# ---- Etapa 1: instalar solo dependencias de producción ----
FROM node:24-alpine3.25@sha256:c20202e30389495313c0525dea9595a486ff2b09dda6bdf40bf95706e2498a54 AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts && npm cache clean --force

# ---- Etapa 2: armar el sistema de archivos mínimo para ejecutar node ----
# Solo el binario de node y las librerías que necesita (detectadas con ldd).
FROM alpine:3.25@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc AS runtime
# apk upgrade: aplica parches de seguridad publicados después del digest
RUN apk upgrade --no-cache && apk add --no-cache libstdc++
COPY --from=deps /usr/local/bin/node /usr/local/bin/node
RUN set -eu; \
    mkdir -p /rootfs/usr/local/bin /rootfs/lib /rootfs/etc /rootfs/tmp; \
    cp /usr/local/bin/node /rootfs/usr/local/bin/node; \
    # Librerías que node carga (libstdc++, libgcc_s, musl), con su ruta original
    for lib in $(ldd /usr/local/bin/node | awk '{ if ($3 ~ /^\//) print $3; else if ($1 ~ /^\//) print $1 }'); do \
        mkdir -p "/rootfs$(dirname "$lib")"; \
        cp -L "$lib" "/rootfs$lib"; \
    done; \
    # Cargador dinámico de musl y su alias libc
    cp -a /lib/ld-musl-*.so.1 /lib/libc.musl-*.so.1 /rootfs/lib/; \
    # Usuario sin privilegios (uid/gid 1000) y /tmp
    echo 'node:x:1000:1000:node:/app:/sbin/nologin' > /rootfs/etc/passwd; \
    echo 'node:x:1000:' > /rootfs/etc/group; \
    chmod 1777 /rootfs/tmp; \
    # Verificar que node arranca solo con lo copiado
    chroot /rootfs /usr/local/bin/node -e "process.exit(0)"

# ---- Etapa 3: imagen final desde cero (sin shell, sin gestor de paquetes) ----
FROM scratch
COPY --from=runtime /rootfs /

ENV NODE_ENV=production
WORKDIR /app

# Dependencias de producción (sin nodemon ni devDependencies)
COPY --from=deps --chown=1000:1000 /app/node_modules ./node_modules

# Solo lo que la app necesita para correr
COPY --chown=1000:1000 package.json server.js ./
COPY --chown=1000:1000 src ./src
COPY --chown=1000:1000 public ./public

# No correr como root
USER 1000:1000

# Puerto por defecto en Railway (la app usa la variable PORT)
EXPOSE 8080

# node directo para que reciba SIGTERM y se apague limpio
ENTRYPOINT ["/usr/local/bin/node"]
CMD ["server.js"]
