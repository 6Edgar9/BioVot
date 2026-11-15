# ==============================================================================
# Etapa 1: Compilación de Flutter Web
# ==============================================================================
FROM ghcr.io/cirruslabs/flutter:stable AS build

WORKDIR /app

# Habilitar soporte Web en Flutter
RUN flutter config --enable-web

# Copiar configuración de dependencias y descargar paquetes
COPY pubspec.yaml ./
RUN flutter pub get

# Copiar el código fuente completo
COPY . .

# Asegurar la generación de archivos de plataforma Web e index.html
RUN flutter create --platforms=web .

# Compilar la aplicación para producción Web
RUN flutter build web --release

# ==============================================================================
# Etapa 2: Servidor Web ligero con Nginx
# ==============================================================================
FROM nginx:alpine

# Configurar Nginx para servir en los puertos 8080 y 80 con soporte SPA
RUN printf 'server {\n\
    listen 80;\n\
    listen 8080;\n\
    server_name localhost;\n\
    root /usr/share/nginx/html;\n\
    index index.html;\n\
    location / {\n\
        try_files $uri $uri/ /index.html;\n\
    }\n\
}\n' > /etc/nginx/conf.d/default.conf

# Copiar los artefactos estáticos generados por Flutter Web
COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 8080 80

CMD ["nginx", "-g", "daemon off;"]
