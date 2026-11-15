# 📖 Explicación Técnica del Código Fuente - QoriApp

Este documento describe la arquitectura interna, los patrones de diseño y el funcionamiento detallado de cada archivo que compone **QoriApp**.

---

## 1. Entrada de la Aplicación y Tema (`lib/main.dart`)

El archivo [`lib/main.dart`](file:///c:/Users/megac/Desktop/Proyectos/bc/QoriApp/lib/main.dart) actúa como punto de entrada (`main()`) inicializando el widget raíz `QoriApp`.

### Decisiones de Diseño:
- **Material 3 con Tema Cibernético:** Se implementa un `ThemeData` en modo oscuro con una paleta cromática deliberadamente elegida para transmitir solidez criptográfica:
  - `scaffoldBackgroundColor (Color(0xFF0A0E17))`: Fondo obsidian profundo que reduce el consumo de energía en pantallas OLED y minimiza la fatiga visual.
  - `primary (Color(0xFF00E5FF))`: Cyan neón para resaltar elementos interactivos clave, botones y estados activos.
  - `secondary (Color(0xFF00E676))`: Verde esmeralda para validaciones criptográficas exitosas y estados verificados.
  - `surface (Color(0xFF131B2E))`: Tarjetas y contenedores con un sutil contraste azul marino.
  - `CardThemeData`: Configuración moderna compatible con Flutter 3.27+, aplicando bordes redondeados (`BorderRadius.circular(16)`) y delineado fino (`BorderSide(0xFF1E293B)`).
- **Ruteo Centralizado:** Define las rutas nombradas iniciales (`/`, `/biometric`, `/voting`), permitiendo navegación declarativa y desacoplada entre pantallas.

---

## 2. Pantalla Principal de Bienvenida (`lib/screens/home_screen.dart`)

El widget `HomeScreen` es un `StatelessWidget` que recibe al elector y establece el marco de confianza y seguridad del proceso.

### Componentes Clave:
- **Emblema de Ciberseguridad:** Contenedor circular con degradado radial y sombra cyan pulsante que enmarca el icono de huella dactilar (`Icons.fingerprint_rounded`).
- **Resumen de Garantías Criptográficas:** Una tarjeta (`Card`) con tres filas informativas construidas mediante la función auxiliar `_buildFeatureRow`:
  1. *Privacidad Cero Conocimiento:* Garantiza la disociación civil mediante *Nullifiers*.
  2. *Consenso Descentralizado:* Asegura que el registro de votos sea inmutable y auditable en la blockchain.
  3. *Criptografía FFI C++:* Informa la integración del motor nativo `QoriProof`.
- **Navegación al Flujo Electoral:** Un botón elevado con estilo hero que ejecuta `Navigator.pushNamed(context, '/biometric')`.

---

## 3. Autenticación Biométrica (`lib/screens/biometric_screen.dart`)

El widget `BiometricScreen` es un `StatefulWidget` que gestiona el ciclo de vida de la acreditación biométrica del votante.

### Funcionamiento del Flujo:
1. **Estado y Variables Reactivas:**
   - `_isLoading (bool)`: Controla la visibilidad del spinner de carga y deshabilita botones durante peticiones concurrentes.
   - `_statusMessage (String?)`: Informa dinámicamente al usuario la fase actual del proceso (ej. *"Escaneando rostro..."*, *"Conectando con QoriGateway..."*).
   - `_gatewayUrl (String)`: URL base del API Gateway (`http://localhost:3000`).
2. **Visor Facial Simulado:**
   - Contenedor circular con borde y resplandor dinámicos (cambia de Cyan a Verde Esmeralda durante el escaneo).
   - Superpone un icono de captura facial junto a un `CircularProgressIndicator` cuando `_isLoading == true`.
3. **Petición HTTP Asíncrona (`_validateBiometric`):**
   - Construye el payload JSON con `device_id`, `biometric_vector` y `timestamp`.
   - Realiza un `http.post` hacia el endpoint `/auth/biometric` con un timeout de 4 segundos.
   - **Manejo de Respuesta:** Al recibir HTTP 200, extrae el `nullifier_seed` del JSON devuelto y navega hacia `VotingScreen(nullifierSeed: ...)`.
   - **Resiliencia y Modo Mock (`_showSimulatedBypassDialog`):** Si el servidor Gateway no está activo localmente durante pruebas visuales, la app captura el error de red y muestra un diálogo amigable que permite al desarrollador continuar con una semilla simulada para probar la UI sin bloqueos.

---

## 4. Cédula Electoral y Emisión del Voto (`lib/screens/voting_screen.dart`)

El widget `VotingScreen` gestiona la elección del candidato, la simulación del cifrado homomórfico ZKP y la emisión final del voto a la blockchain.

### Elementos Principales:
- **Badge de Sesión Criptográfica:** Muestra en la parte superior el `nullifierSeed` activo en tipografía monospace, demostrando trazabilidad criptográfica sin vinculación de identidad.
- **Lista Dinámica de Candidatos:**
  - `_candidates`: Lista estructurada de opciones electorales con nombre, partido, lema, icono y color característico.
  - Las tarjetas (`InkWell` + `AnimatedContainer`) reaccionan a la selección actualizando `_selectedCandidateId` y aplicando un borde luminoso cyan con elevación.
- **Generación Local de ZKP y Cifrado:**
  - Al pulsar *"Emitir Voto Seguro"*, se activa `_isProcessing = true` y se muestra el indicador con el mensaje:
    > *"Cifrando voto y generando ZKP localmente..."*
  - Se simula la computación matemática de:
    - `nullifier_hash`: Función hash criptográfica derivada del `nullifierSeed`.
    - `encrypted_vote`: Papeleta cifrada con llave pública de la elección.
    - `zkp_proof`: Prueba de conocimiento cero (ej. SNARK) que demuestra voto válido.
- **Transmisión a Gateway:**
  - Realiza un `http.post` hacia `/vote/cast`.
  - Recibe el `tx_hash` de confirmación en la red.
- **Pantalla de Éxito (`_buildSuccessScreen`):**
  - Muestra un sello de verificación verde esmeralda.
  - Presenta un recibo electoral detallado con el *TX Hash*, *Nullifier Hash*, *Timestamp UTC* y estado de confirmación.
  - Proporciona un botón para reiniciar la sesión de forma segura (`Navigator.pushNamedAndRemoveUntil`).

---

## 5. Configuración de Paquetes (`pubspec.yaml`)

- `http: ^1.2.0`: Librería estándar para peticiones HTTP/REST hacia el API Gateway Node.js.
- `ffi: ^2.1.0`: Soporte para Foreign Function Interface (FFI), permitiendo invocar funciones nativas en C/C++ directamente desde Dart (indispensable para el motor de pruebas ZKP `QoriProof`).
- `cupertino_icons: ^1.0.6`: Iconografía compatible para despliegues multiplataforma.

---

## 6. Dockerfile Multi-Stage (`Dockerfile`)

El archivo Dockerfile divide la construcción en dos fases optimizadas:

```dockerfile
# ETAPA 1: Construcción (SDK Flutter Completo)
FROM ghcr.io/cirruslabs/flutter:stable AS build
WORKDIR /app
RUN flutter config --enable-web
COPY pubspec.yaml ./
RUN flutter pub get
COPY . .
RUN flutter create --platforms=web .
RUN flutter build web --release

# ETAPA 2: Producción (Servidor Nginx Alpine ultraligero)
FROM nginx:alpine
# Configuración con soporte SPA para evitar errores 404 en refresh
RUN printf 'server {\n listen 80;\n listen 8080;\n ... }' > /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html
EXPOSE 8080 80
CMD ["nginx", "-g", "daemon off;"]
```

### Ventajas de este Enfoque:
1. **Seguridad y Tamaño Mínimo:** La imagen final solo contiene los archivos estáticos HTML/JS/WASM y el binario de Nginx (~25 MB), excluyendo completamente el SDK de Flutter y herramientas de compilación.
2. **Compatibilidad SPA:** La directiva `try_files $uri $uri/ /index.html;` permite que las rutas de Flutter funcionen correctamente al recargar el navegador.
3. **Puertos Duales:** Escucha tanto en el puerto `80` como en el `8080`.
