# QoriGateway 🏛️⚡

**API Gateway Central y Orquestador de la Red de Votación Descentralizada Qori**

`QoriGateway` es el núcleo de integración y orquestación del sistema de votación electrónica y criptográfica **Qori**. Actúa como el punto de entrada unificado para clientes móviles y puestos de votación, coordinando la autenticación biométrica, la persistencia inmutable en la red blockchain empresarial **Hyperledger Fabric**, y el escrutinio de votos mediante criptografía homomórfica y descifrado umbral (*Threshold Decryption*).

---

## 📐 Arquitectura del Ecosistema

```mermaid
flowchart TD
    Client["📱 Cliente Móvil / Elector"]
    Gateway["🌐 QoriGateway (Node.js / Express)"]

    subgraph Microservicios Externos
        Vision["👁️ QoriVision (Python)\nBiometría y Validación Facial"]
        Fabric["🔗 Hyperledger Fabric (Chaincode)\nLedger Inmutable y Nullifiers"]
        Core["⚙️ QoriCore (C++)\nSuma Homomórfica"]
        Key["🔐 QoriKey (Python)\nDescifrado Umbral (Threshold)"]
    end

    Client -->|"1. POST /auth/biometric (DNI + Foto)"| Gateway
    Gateway -->|"Reenvío multipart"| Vision
    Vision -->|"Verified (nullifier_seed)"| Gateway
    Gateway -->|"nullifier_seed"| Client

    Client -->|"2. POST /vote/cast (Nullifier + Ciphertext + ZKP)"| Gateway
    Gateway -->|"contract.submitTransaction('CastVote', ...)"| Fabric
    Fabric -->|"Tx Confirmation"| Gateway
    Gateway -->|"Éxito Voto Registrado"| Client

    Client -->|"3. GET /tally/result"| Gateway
    Gateway -->|"contract.evaluateTransaction('QueryTally')"| Fabric
    Fabric -->|"Array Votos Cifrados"| Gateway
    Gateway -->|"Array de Cifrados"| Core
    Core -->|"Total Cifrado (Suma Homomórfica)"| Gateway
    Gateway -->|"Total Cifrado + Shares"| Key
    Key -->|"Escrutinio Final en Claro"| Gateway
    Gateway -->|"Resultado Electoral Final"| Client
```

---

## 🚀 Endpoints de la API

### 1. Verificación de Estado
- **`GET /health`**
- **Respuesta `200 OK`:**
  ```json
  {
    "service": "QoriGateway",
    "status": "UP",
    "timestamp": "2026-11-14T17:42:00.000Z"
  }
  ```

---

### 2. Autenticación Biométrica
- **`POST /auth/biometric`**
- **Content-Type**: `multipart/form-data`
- **Body**:
  - `dni`: Documento Nacional de Identidad (`string`).
  - `image`: Archivo de fotografía facial del votante (`binary`).
- **Comportamiento**: Transmite la imagen y DNI a `QoriVision` (`http://qorivision:8081/api/verify`).
- **Respuesta `200 OK` (Éxito)**:
  ```json
  {
    "status": "verified",
    "dni": "70123456",
    "nullifier_seed": "0x7a9c8e1f04b2a3c5d6e7f8091a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9012"
  }
  ```
- **Respuesta `401 Unauthorized` (Rechazo)**:
  ```json
  {
    "status": "unverified",
    "error": "La verificación biométrica ha sido rechazada por QoriVision."
  }
  ```

---

### 3. Emisión y Asentamiento del Voto
- **`POST /vote/cast`**
- **Content-Type**: `application/json`
- **Body**:
  ```json
  {
    "nullifier": "0x3f9a72b8c9d0123456789abcdef0123456789abcdef0123456789abcdef01234",
    "ciphertext": "0x89ab12cd34ef567890abcdef1234567890abcdef1234567890abcdef12345678",
    "zkp": "0x1234...proof...abcd"
  }
  ```
- **Comportamiento**: Conecta con el contrato inteligente `QoriChaincode` en Hyperledger Fabric mediante el SDK `fabric-network` y ejecuta `submitTransaction('CastVote', nullifier, ciphertext, zkp)`. Previene doble votación validando la unicidad del nullifier.
- **Respuesta `200 OK`**:
  ```json
  {
    "message": "Voto registrado exitosamente en Hyperledger Fabric.",
    "fabricResult": {
      "txId": "tx_a1b2c3d4e5f6",
      "status": "VALID"
    }
  }
  ```

---

### 4. Orquestación del Escrutinio Criptográfico
- **`GET /tally/result`**
- **Comportamiento**:
  1. Extrae los votos cifrados del Ledger llamando a `contract.evaluateTransaction('QueryTally')`.
  2. Envía el array a `QoriCore` (`http://qoricore:8080/api/tally`) para la suma homomórfica.
  3. Reenvía el acumulador cifrado junto con los shares de las autoridades electorales a `QoriKey` (`http://qorikey:8082/api/decrypt_tally`).
  4. Retorna el resultado final del escrutinio en texto claro.
- **Respuesta `200 OK`**:
  ```json
  {
    "status": "success",
    "total_votes_processed": 1500,
    "encrypted_total": "0xdeadbeef1234...",
    "final_result": {
      "Candidato_A": 850,
      "Candidato_B": 620,
      "Votos_Blancos": 30
    },
    "timestamp": "2026-11-14T17:45:00.000Z"
  }
  ```

---

## 🛠️ Variables de Entorno

| Variable | Descripción | Valor por Defecto |
| :--- | :--- | :--- |
| `PORT` | Puerto de escucha de QoriGateway | `3000` |
| `QORI_VISION_URL` | Endpoint de verificación biométrica de QoriVision | `http://qorivision:8081/api/verify` |
| `QORI_CORE_URL` | Endpoint de suma homomórfica en C++ (QoriCore) | `http://qoricore:8080/api/tally` |
| `QORI_KEY_URL` | Endpoint de descifrado umbral en Python (QoriKey) | `http://qorikey:8082/api/decrypt_tally` |
| `FABRIC_MOCK` | Habilita emulación local del SDK Fabric para desarrollo/pruebas | `true` |
| `FABRIC_CCP` | Perfil de conexión de Hyperledger Fabric (JSON string) | `{}` |

---

## 📦 Despliegue Rápido

### Opción 1: Usando el script unificado de despliegue
```bash
chmod +x build_qorigateway.sh
./build_qorigateway.sh
```

### Opción 2: Docker directo
```bash
docker build -t qorigateway-image .
docker run -d --name qorigateway-app -p 3000:3000 qorigateway-image
```

### Opción 3: Ejecución Local
```bash
npm install
npm start
```

---

## 📖 Documentación Adicional
Para un desglose técnico detallado del diseño de software, patrones de microservicios y adaptación del SDK de Hyperledger Fabric, consulta [EXPLANATION.md](file:///c:/Users/megac/Desktop/Proyectos/bc/QoriGateway/EXPLANATION.md).

---

## 📄 Licencia
Este proyecto se encuentra bajo la licencia **MIT**. Consulta el archivo [LICENSE](file:///c:/Users/megac/Desktop/Proyectos/bc/QoriGateway/LICENSE) para más detalles.
