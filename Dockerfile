# Folding Table server with the web app, in one image.
#   docker build -t cardhouse .
#   docker run -p 8080:8080 -v cardhouse-data:/data cardhouse

FROM ghcr.io/cirruslabs/flutter:stable AS web
WORKDIR /src
COPY . .
RUN cd app && flutter pub get && flutter build web --release

FROM dart:stable AS server
WORKDIR /src
COPY packages packages
COPY server server
RUN cd server && dart pub get && dart compile exe bin/server.dart -o /cardhouse-server

FROM debian:stable-slim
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
ENV PORT=8080 DATA_DIR=/data WEB_ROOT=/app/web
VOLUME /data
EXPOSE 8080
CMD ["/app/cardhouse-server"]
