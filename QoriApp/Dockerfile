# ==============================================================================
# QoriApp - Linux Desktop & Dart FFI Cryptographic Engine Test Runner
# ==============================================================================
FROM dart:stable AS ffi-runner

WORKDIR /app

# Instalar dependencias nativas del sistema (GNU MP para el núcleo C++ de Paillier)
RUN apt-get update && apt-get install -y --no-install-recommends \
    libgmp10 \
    curl \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Copiar configuración de dependencias puras Dart para CLI/Test Runner
COPY pubspec_ffi.yaml ./pubspec.yaml
RUN dart pub get

# Copiar código fuente de la aplicación y binarios
COPY . .

# Instalar la librería compartida dinámica de C++ en las rutas del sistema
RUN mkdir -p /app/linux /usr/local/lib && \
    (cp linux/libqoriproof.so /usr/local/lib/libqoriproof.so 2>/dev/null || cp libqoriproof.so /usr/local/lib/libqoriproof.so 2>/dev/null || true) && \
    ldconfig

ENV QORI_GATEWAY_URL="http://qorigateway:3000"

# Comando por defecto: ejecutar prueba integral FFI (C++ -> Dart -> Gateway -> Fabric)
CMD ["dart", "run", "bin/test_ffi.dart"]
