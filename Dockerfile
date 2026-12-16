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
COPY --from=server /runtime/ /
COPY --from=server /cardhouse-server /app/cardhouse-server
COPY --from=web /src/app/build/web /app/web
ENV PORT=8080 DATA_DIR=/data WEB_ROOT=/app/web
VOLUME /data
EXPOSE 8080
CMD ["/app/cardhouse-server"]
