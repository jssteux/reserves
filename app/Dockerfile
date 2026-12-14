# Construction de l'app Flutter Web
FROM ghcr.io/cirruslabs/flutter:3.35.7 AS build
WORKDIR /src
COPY pubspec.yaml ./
RUN flutter pub get
COPY . .
# API_URL vide : l'app appelle /api sur la même origine, relayé par nginx vers le conteneur de l'API.
RUN flutter build web --release --dart-define=API_URL=

# Service par nginx
FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /src/build/web /usr/share/nginx/html
EXPOSE 80
