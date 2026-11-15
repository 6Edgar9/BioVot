# 🛡️ QoriApp - Cliente Elector Blockchain & ZKP

[![Flutter](https://img.shields.io/badge/Flutter-3.27+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.0+-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Docker](https://img.shields.io/badge/Docker-Multi--Stage-2496ED?logo=docker&logoColor=white)](https://www.docker.com/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Security](https://img.shields.io/badge/Privacy-ZKP%20%26%20Nullifiers-00E5FF.svg)](#seguridad-y-privacidad)

**QoriApp** es la aplicación cliente móvil/web diseñada para el elector dentro del ecosistema de votación electrónica segura **QoriVote**. Permite a los ciudadanos autenticar su identidad, cifrar su papeleta de forma homomórfica y emitir su sufragio de forma anónima y verificable utilizando pruebas de conocimiento cero (**Zero-Knowledge Proofs - ZKP**) y consenso en **Blockchain**.

---

## 🚀 Inicio Rápido

### Opción 1: Despliegue con Docker (Recomendado para Pruebas Web)

El proyecto incluye un script de automatización que crea y compila todo el entorno en un contenedor Nginx optimizado:

```bash
# Ejecutar script de construcción y despliegue
bash build_qoriapp_skeleton.sh
```

Una vez completado el proceso, la interfaz web estará disponible en:
👉 **[http://localhost:4000](http://localhost:4000)**

### Opción 2: Ejecución Local con Flutter SDK

Si tienes Flutter SDK instalado en tu estación de trabajo:

```bash
# Obtener dependencias
flutter pub get

# Ejecutar en navegador web
flutter run -d chrome

# O compilar directamente para web
flutter build web --release
```

---

## 🏛️ Arquitectura del Sistema

```mermaid
sequenceDiagram
    autonumber
    actor Elector as Elector (QoriApp)
    participant Gateway as QoriGateway (Node.js)
    participant Blockchain as Ledger Blockchain

    Note over Elector: Paso 1: Autenticación Biométrica
    Elector->>Gateway: POST /auth/biometric {device_id, biometric_vector}
    Gateway-->>Elector: 200 OK {nullifier_seed, status}

    Note over Elector: Paso 2: Cifrado ZKP Local (QoriProof C++)
    Elector->>Elector: Calcula Nullifier Hash + Cifra papeleta + Genera ZKP

    Note over Elector: Paso 3: Emisión de Voto Anónimo
    Elector->>Gateway: POST /vote/cast {nullifier_hash, encrypted_vote, zkp_proof}
    Gateway->>Blockchain: Valida ZKP y registra en Smart Contract
    Blockchain-->>Gateway: TX Confirmada
    Gateway-->>Elector: 200 OK {tx_hash, receipt}
```

---

## 📦 Estructura del Repositorio

```text
QoriApp/
├── build_qoriapp_skeleton.sh         # Script automatizado para regenerar y compilar en Docker
├── Dockerfile                        # Multi-stage build (Flutter SDK Web -> Nginx Alpine)
├── pubspec.yaml                      # Configuración de Flutter, paquetes http y ffi
├── README.md                         # Documentación general del proyecto
├── EXPLANATION.md                    # Explicación técnica detallada del código fuente
├── LICENSE                           # Licencia MIT
└── lib/
    ├── main.dart                     # Punto de entrada y configuración de tema cibernético
    └── screens/
        ├── home_screen.dart          # Bienvenida y acceso al proceso electoral
        ├── biometric_screen.dart     # Visor biométrico y conexión con /auth/biometric
        └── voting_screen.dart        # Cédula electoral, cómputo ZKP y envío a /vote/cast
```

---

## 🔌 Integración con QoriGateway (API REST)

La aplicación se comunica con el API Gateway en `http://localhost:3000`:

### 1. Validación Biométrica
- **Endpoint:** `POST /auth/biometric`
- **Payload:**
  ```json
  {
    "device_id": "qoriapp-voter-node-01",
    "biometric_vector": "mock_sha256_electoral_face_descriptor_9a8b7c",
    "timestamp": "2026-11-14T23:30:00.000Z"
  }
  ```
- **Respuesta esperada:**
  ```json
  {
    "status": "verified",
    "nullifier_seed": "seed_zkp_9f81a7b..."
  }
  ```

### 2. Emisión del Voto Cifrado
- **Endpoint:** `POST /vote/cast`
- **Payload:**
  ```json
  {
    "nullifier_hash": "nullifier_0x9a8f...",
    "encrypted_vote": "enc_ballot_v_cand_01_0x...",
    "zkp_proof": "zkp_snark_proof_alpha_beta_gamma_0x...",
    "candidate_id": "cand_01",
    "timestamp": "2026-11-14T23:30:15.000Z"
  }
  ```
- **Respuesta esperada:**
  ```json
  {
    "status": "success",
    "tx_hash": "0x7b1c4e9f82d3a560124bce..."
  }
  ```

> [!NOTE]
> Durante pruebas de desarrollo sin un backend activo, la aplicación detecta la indisponibilidad de red y permite continuar mediante semillas simuladas (*Mock Bypass*), asegurando la fluidez en pruebas visuales y de UX.

---

## 🔐 Seguridad y Privacidad

- **Desacoplamiento de Identidad:** Mediante el esquema de *Nullifiers*, el padrón electoral puede verificar que un votante está habilitado y que no ha votado dos veces, sin revelar jamás por quién votó.
- **Preparado para FFI C++ (`ffi: ^2.1.0`):** La arquitectura incluye enlaces nativos para integrar la librería de bajo nivel `QoriProof`, encargada de calcular circuitos aritméticos de conocimiento cero directamente en el chip del dispositivo.
- **Transparencia Verificable:** Cada papeleta emitida genera un recibo criptográfico (*TX Hash*) que el elector puede auditar en cualquier nodo explorador de la blockchain.

---

## 📄 Licencia

Este proyecto está licenciado bajo los términos de la [Licencia MIT](LICENSE).
