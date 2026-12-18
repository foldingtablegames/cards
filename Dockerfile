# Folding Table server with the web app, in one image.
#   docker build -t cardhouse .
#   docker run -p 8080:8080 -v cardhouse-data:/data cardhouse
#
# Base images come from mirror.gcr.io (Google's Docker Hub mirror): Docker Hub
# rate-limits GitHub Actions runner IPs (429 on auth.docker.io), which breaks
# CI builds at random.

FROM mirror.gcr.io/library/debian:stable-slim AS web
# Pin Flutter by version: cirruslabs/flutter images lag behind (their newest
# tag ships Dart 3.12, the app needs ^3.14.3). Install the official stable
# tarball that matches the app's SDK constraint.
ARG FLUTTER_VERSION=3.50.3
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git xz-utils file \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
        -o /tmp/flutter.tar.xz \
    && mkdir /flutter \
    && tar -xJf /tmp/flutter.tar.xz -C /flutter --strip-components=1 --no-same-owner \
    && rm /tmp/flutter.tar.xz
ENV PUB_CACHE=/pub-cache PATH=/flutter/bin:/flutter/bin/cache/dart-sdk/bin:$PATH
WORKDIR /src
COPY . .
# --no-web-resources-cdn bundles CanvasKit, so browsers never fetch it from
# Google's CDN (see PRIVACY.md).
RUN cd app && flutter pub get && flutter build web --release --no-web-resources-cdn

FROM mirror.gcr.io/library/dart:stable AS server
WORKDIR /src
COPY packages packages
COPY server server
RUN cd server && dart pub get && dart compile exe bin/server.dart -o /cardhouse-server

FROM mirror.gcr.io/library/caddy:2 AS caddy

FROM mirror.gcr.io/library/debian:stable-slim
# dart compile exe bundles its runtime libraries under /runtime in the build
# stage. Merge each top-level directory into the matching real directory:
# debian:stable-slim has /lib and /lib64 as usr-merge symlinks, so a blanket
# COPY to / fails with "cannot copy to non-directory".
COPY --from=server /runtime/etc/ /etc/
COPY --from=server /runtime/usr/ /usr/
COPY --from=server /runtime/lib/ /usr/lib/
COPY --from=server /runtime/lib64/ /usr/lib64/
COPY --from=server /cardhouse-server /app/cardhouse-server
COPY --from=web /src/app/build/web /app/web
# Caddy fronts the game server (see deploy/Caddyfile.container): it strips
# the `Connection: upgrade` header CapRover's nginx puts on every request,
# which makes Dart's HTTP layer deliver empty request bodies. Caddy listens
# on the container's HTTP port; the server binds PORT behind it.
COPY --from=caddy /usr/bin/caddy /usr/local/bin/caddy
COPY deploy/Caddyfile.container /etc/caddy/Caddyfile
COPY deploy/container-entrypoint /entrypoint
RUN chmod +x /entrypoint
ENV PORT=8081 DATA_DIR=/data WEB_ROOT=/app/web
VOLUME /data
EXPOSE 8080
ENTRYPOINT ["/bin/sh", "/entrypoint"]
