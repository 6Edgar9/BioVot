# Desglose Técnico y Arquitectura de Código - QoriGateway 📚

Este documento proporciona una explicación exhaustiva y detallada de los componentes, decisiones de diseño, patrones de microservicios e integraciones criptográficas que componen **QoriGateway**.

---

## 1. El Rol de QoriGateway en la Arquitectura

En un sistema de votación descentralizada y anónima como **Qori**, convergen tecnologías heterogéneas:
- **Python (QoriVision & QoriKey)**: Visión computacional, biometría y criptografía de umbral.
- **C++ (QoriCore)**: Operaciones matemáticas homomórficas de alto rendimiento (e.g. criptosistemas Paillier o ElGamal sobre curvas elípticas).
- **Go / Java (Hyperledger Fabric)**: Red permissionada con consenso distribuido y chaincode para persistencia inmutable.
- **Node.js (QoriGateway)**: API Gateway asíncrono, no bloqueante y de alta concurrencia encargado de desacoplar los clientes externos de la topología interna del clúster.

`QoriGateway` actúa como **Fachada de Microservicios (*API Gateway Pattern*)** y **Orquestador (*Saga / Orchestration Pattern*)**, garantizando que ninguna entidad externa interactúe directamente con la red de Fabric ni con los servicios criptográficos de bajo nivel.

---

## 2. Análisis Detallado de `package.json`

```json
{
  "name": "qorigateway",
  "version": "1.0.0",
  "dependencies": {
    "axios": "^1.6.8",
    "cors": "^2.8.5",
    "express": "^4.19.2",
    "fabric-network": "^2.2.20",
    "form-data": "^4.0.0",
    "multer": "^1.4.5-lts.1"
  }
}
```

- **`express`**: Framework web minimalista para definir el enrutamiento HTTP y middlewares.
- **`cors`**: Permite peticiones seguras de origen cruzado desde aplicaciones web de administración y clientes de votación.
- **`multer`**: Middleware para la gestión de peticiones `multipart/form-data`. Esencial para procesar las imágenes biométricas enviadas por el votante.
- **`form-data`**: Permite reconstruir flujos de transmisión `multipart` en el backend para canalizar la imagen hacia el microservicio `QoriVision` sin tener que escribirla en el disco.
- **`axios`**: Cliente HTTP basado en promesas utilizado para la comunicación inter-servicios (hacia `QoriVision`, `QoriCore` y `QoriKey`).
- **`fabric-network`**: SDK oficial de Hyperledger Fabric para Node.js. Provee las abstracciones de alto nivel `Gateway`, `Network`, `Contract` y `Wallet` para interactuar con la red blockchain.

---

## 3. Análisis Detallado de `server.js`

### 3.1. Gestión de Memoria y Seguridad en la Biometría
```javascript
const storage = multer.memoryStorage();
const upload = multer({
  storage,
  limits: { fileSize: 10 * 1024 * 1024 }
});
```
- **Principio de Mínima Retención de Datos**: Las imágenes faciales de los votantes se almacenan **únicamente en memoria RAM** (`req.file.buffer`). Nunca tocan el sistema de archivos del contenedor del Gateway, mitigando vectores de ataque de persistencia de datos biométricos sensibles.

---

### 3.2. Abstracción y Adaptación del SDK de Hyperledger Fabric
Hyperledger Fabric exige una distinción fundamental entre dos tipos de operaciones:
1. **`submitTransaction` (Escritura)**: Envía la transacción a los peers endosantes, recopila las firmas, la transmite al servicio de ordenación (*Orderer*) y espera el evento de confirmación en el bloque. Se utiliza para asentar votos.
2. **`evaluateTransaction` (Lectura)**: Ejecuta el chaincode en un peer local sin pasar por el Orderer, ideal para consultar el estado del Ledger (como la lista de votos cifrados).

#### La Clase `MockFabricLedger`
Para permitir el desarrollo y pruebas del Gateway sin requerir que la red Fabric esté levantada simultáneamente:
```javascript
class MockFabricLedger {
  constructor() {
    this.nullifiers = new Set();
    this.votes = [...];
  }

  castVote(nullifier, ciphertext, zkp) {
    if (this.nullifiers.has(nullifier)) {
      throw new Error(`Double voting detected: Nullifier ${nullifier} already exists on ledger`);
    }
    this.nullifiers.add(nullifier);
    this.votes.push({ nullifier, ciphertext, zkp, timestamp: new Date().toISOString() });
    return { txId: 'tx_' + ..., status: 'VALID' };
  }

  queryTally() {
    return this.votes.map(v => v.ciphertext);
  }
}
```
- **Protección contra Doble Votación**: Implementa un conjunto de `nullifiers` (`Set`). Si un votante intenta reutilizar un nullifier ya registrado, el método lanza una excepción de manera análoga al Chaincode en producción.

#### La Función `getFabricContract()`
Implementa el patrón *Adapter*:
```javascript
async function getFabricContract() {
  const isMock = process.env.FABRIC_MOCK !== 'false';

  if (isMock) {
    return {
      submitTransaction: async (fnName, ...args) => { ... },
      evaluateTransaction: async (fnName, ...args) => { ... }
    };
  }

  // Conexión real con el SDK de Fabric
  const gateway = new Gateway();
  const wallet = await Wallets.newFileSystemWallet('./wallet');
  const ccp = JSON.parse(process.env.FABRIC_CCP || '{}');

  await gateway.connect(ccp, {
    wallet,
    identity: 'appUser',
    discovery: { enabled: true, asLocalhost: false }
  });

  const network = await gateway.getNetwork('qorichannel');
  return network.getContract('QoriChaincode');
}
```
Esto permite cambiar de modo simulado a modo producción simplemente cambiando la variable de entorno `FABRIC_MOCK=false` y suministrando el Connection Profile (`FABRIC_CCP`).

---

### 3.3. Endpoint 1: Autenticación Biométrica (`POST /auth/biometric`)
```javascript
app.post('/auth/biometric', upload.single('image'), async (req, res) => { ... });
```
1. Extrae el DNI y la imagen (`req.file.buffer`).
2. Genera un objeto `FormData` con la cabecera correspondiente (`multipart/form-data`).
3. Envía una petición HTTP POST a `QoriVision` (`http://qorivision:8081/api/verify`).
4. Si la respuesta de `QoriVision` valida la coincidencia facial del DNI, retorna el `nullifier_seed` criptográfico.
5. Si no coincide o falla, responde inmediatamente con `HTTP 401 Unauthorized`.

---

### 3.4. Endpoint 2: Registro de Voto (`POST /vote/cast`)
```javascript
app.post('/vote/cast', async (req, res) => { ... });
```
1. Recibe la tupla criptográfica del voto:
   - `nullifier`: Hash ciego que garantiza que el elector sólo vote una vez sin revelar su identidad.
   - `ciphertext`: Voto cifrado homomórficamente.
   - `zkp`: Prueba de conocimiento cero (*Zero-Knowledge Proof*) que demuestra que el voto cifrado es válido (e.g. pertenece al conjunto de candidatos permitidos) sin revelar la opción elegida.
2. Invoca el contrato inteligente en Fabric:
   ```javascript
   await contract.submitTransaction('CastVote', nullifier, ciphertext, zkp);
   ```
3. Retorna éxito si la transacción fue validada y ordenada.

---

### 3.5. Endpoint 3: Pipeline de Escrutinio Criptográfico (`GET /tally/result`)
Este endpoint implementa una orquestación en cascada de tres pasos:
```mermaid
sequenceDiagram
    participant Gateway as QoriGateway
    participant Fabric as Hyperledger Fabric
    participant Core as QoriCore (C++)
    participant Key as QoriKey (Python)

    Gateway->>Fabric: evaluateTransaction('QueryTally')
    Fabric-->>Gateway: Array de Ciphertexts [c_1, c_2, ..., c_n]
    Gateway->>Core: POST /api/tally { votes: [c_1, ...] }
    Note over Core: Adición Homomórfica: C_total = Π c_i (mod n^2)
    Core-->>Gateway: { encrypted_total: C_total }
    Gateway->>Key: POST /api/decrypt_tally { encrypted_total, shares }
    Note over Key: Reconstrucción Umbral de Llaves & Descifrado
    Key-->>Gateway: { tally: { "A": 850, "B": 620 } }
```

1. **Paso 1 (Extracción de Ledger)**: Consulta todos los votos cifrados mediante `evaluateTransaction('QueryTally')`.
2. **Paso 2 (Suma Homomórfica)**: Envía los votos cifrados a `QoriCore` (`http://qoricore:8080/api/tally`). Gracias a las propiedades homomórficas, $Enc(m_1) \cdot Enc(m_2) = Enc(m_1 + m_2)$, permitiendo sumar todos los votos sin descifrar ninguno de ellos individualmente.
3. **Paso 3 (Descifrado Umbral)**: Envía el total cifrado a `QoriKey` (`http://qorikey:8082/api/decrypt_tally`) junto con las firmas/shares autorizadas (ONPE, JNE, veedores internacionales). Solo el total es descifrado, preservando el secreto absoluto del voto de cada ciudadano.

---

## 4. Análisis Detallado del `Dockerfile`

```dockerfile
FROM node:18-alpine

WORKDIR /usr/src/app

COPY package*.json ./
RUN npm install --production

COPY server.js ./

EXPOSE 3000

CMD ["node", "server.js"]
```

- **Base `node:18-alpine`**: Proporciona una imagen base sumamente ligera (< 180MB) y con una superficie de ataque mínima.
- **Aprovechamiento de la Caché de Capas de Docker**: `COPY package*.json ./` se ejecuta antes de copiar el código fuente. Esto evita reinstalar las dependencias de `npm` si únicamente cambia `server.js`.
- **Flag `--production`**: Omite la instalación de dependencias de desarrollo, reduciendo el tamaño final de la imagen.

---

## 5. Script de Despliegue `build_qorigateway.sh`

El script unificado utiliza *Here-Documents* (`cat << 'EOF'`) con comillas simples alrededor de `EOF` para evitar la expansión accidental de variables de entorno de Bash durante la escritura de archivos de JavaScript. Automatiza de extremo a extremo:
1. Escritura directa de archivos fuente en la raíz del proyecto (`package.json`, `server.js`, `Dockerfile`).
2. Construcción de la imagen Docker `qorigateway-image`.
3. Detención y remoción segura de contenedores previos `qorigateway-app`.
4. Ejecución del contenedor exponiendo el puerto `3000`.
