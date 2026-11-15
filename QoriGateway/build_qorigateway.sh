#!/bin/bash
set -e

echo "=========================================================="
echo "   Iniciando despliegue de QoriGateway (API Gateway)      "
echo "=========================================================="

# 1. Generar package.json
echo "[+] Generando package.json..."
cat << 'EOF' > package.json
{
  "name": "qorigateway",
  "version": "1.0.0",
  "description": "API Gateway central para el sistema de votación descentralizada Qori",
  "main": "server.js",
  "scripts": {
    "start": "node server.js"
  },
  "dependencies": {
    "axios": "^1.6.8",
    "cors": "^2.8.5",
    "express": "^4.19.2",
    "fabric-network": "^2.2.20",
    "form-data": "^4.0.0",
    "multer": "^1.4.5-lts.1"
  }
}
EOF

# 3. Generar server.js
echo "[+] Generando server.js..."
cat << 'EOF' > server.js
const express = require('express');
const cors = require('cors');
const multer = require('multer');
const axios = require('axios');
const FormData = require('form-data');
const { Gateway, Wallets } = require('fabric-network');

const app = express();
const PORT = process.env.PORT || 3000;

// Configuración de Middlewares
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Configuración de Multer para almacenamiento en memoria (para reenvío de biometría)
const storage = multer.memoryStorage();
const upload = multer({
  storage,
  limits: { fileSize: 10 * 1024 * 1024 } // Límite de 10MB por fotografía
});

// URLs de microservicios en la red Docker virtual
const QORI_VISION_URL = process.env.QORI_VISION_URL || 'http://qorivision:8081/api/verify';
const QORI_CORE_URL   = process.env.QORI_CORE_URL   || 'http://qoricore:8080/api/tally';
const QORI_KEY_URL    = process.env.QORI_KEY_URL    || 'http://qorikey:8082/api/decrypt_tally';

// =========================================================================
// MOCK & ABSTRACCIÓN DEL SDK DE HYPERLEDGER FABRIC (fabric-network)
// Prototipo estructurado según especificación de Fabric Gateway & Contract
// =========================================================================
class MockFabricLedger {
  constructor() {
    this.nullifiers = new Set();
    this.votes = [
      {
        nullifier: "0x3f9a72b8c9d0123456789abcdef0123456789abcdef0123456789abcdef01234",
        ciphertext: "0x89ab12cd34ef567890abcdef1234567890abcdef1234567890abcdef12345678",
        timestamp: "2026-11-14T12:00:00Z"
      },
      {
        nullifier: "0x8a7b6c5d4e3f2a10123456789abcdef0123456789abcdef0123456789abcdef0",
        ciphertext: "0x567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef1234",
        timestamp: "2026-11-14T12:05:00Z"
      }
    ];
  }

  castVote(nullifier, ciphertext, zkp) {
    if (this.nullifiers.has(nullifier)) {
      throw new Error(`Double voting detected: Nullifier ${nullifier} already exists on ledger`);
    }
    this.nullifiers.add(nullifier);
    this.votes.push({
      nullifier,
      ciphertext,
      zkp,
      timestamp: new Date().toISOString()
    });
    return {
      txId: 'tx_' + Math.random().toString(36).substring(2, 15) + Math.random().toString(36).substring(2, 15),
      status: 'VALID'
    };
  }

  queryTally() {
    return this.votes.map(v => v.ciphertext);
  }
}

const mockLedger = new MockFabricLedger();

/**
 * Obtiene el contrato 'QoriChaincode' del canal de Fabric.
 * Sigue la arquitectura estándar de fabric-network:
 * Gateway.connect() -> getNetwork() -> getContract()
 */
async function getFabricContract() {
  const isMock = process.env.FABRIC_MOCK !== 'false';

  if (isMock) {
    // Retorna una instancia simulada con la misma interfaz que fabric-network Contract
    return {
      submitTransaction: async (fnName, ...args) => {
        if (fnName === 'CastVote') {
          const [nullifier, ciphertext, zkp] = args;
          return mockLedger.castVote(nullifier, ciphertext, zkp);
        }
        throw new Error(`Chaincode method ${fnName} not recognized`);
      },
      evaluateTransaction: async (fnName, ...args) => {
        if (fnName === 'QueryTally') {
          const tally = mockLedger.queryTally();
          return Buffer.from(JSON.stringify(tally));
        }
        throw new Error(`Chaincode method ${fnName} not recognized`);
      }
    };
  }

  // Estructura real de fabric-network SDK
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

// =========================================================================
// RUTAS Y ENDPOINTS DEL API GATEWAY
// =========================================================================

/**
 * Health check del Gateway
 */
app.get('/health', (req, res) => {
  res.status(200).json({
    service: 'QoriGateway',
    status: 'UP',
    timestamp: new Date().toISOString()
  });
});

/**
 * ENDPOINT 1: POST /auth/biometric
 * Recibe DNI y fotografía (multer). Delega a QoriVision (Python) para verificación.
 * Si es exitoso, retorna el 'nullifier_seed'. Si falla, HTTP 401.
 */
app.post('/auth/biometric', upload.single('image'), async (req, res) => {
  const { dni } = req.body;
  const imageFile = req.file;

  if (!dni || !imageFile) {
    return res.status(400).json({
      error: 'Parámetros requeridos faltantes: se requiere DNI e imagen (multipart/form-data).'
    });
  }

  try {
    console.log(`[QoriGateway] Delegando verificación biométrica para DNI ${dni} a QoriVision...`);

    const form = new FormData();
    form.append('dni', dni);
    form.append('image', imageFile.buffer, {
      filename: imageFile.originalname || 'face.jpg',
      contentType: imageFile.mimetype || 'image/jpeg'
    });

    const visionResponse = await axios.post(QORI_VISION_URL, form, {
      headers: {
        ...form.getHeaders()
      },
      timeout: 10000
    });

    if (visionResponse.data && visionResponse.data.status === 'verified') {
      console.log(`[QoriGateway] Biometría verificada para DNI ${dni}. Retornando nullifier_seed.`);
      return res.status(200).json({
        status: 'verified',
        dni: dni,
        nullifier_seed: visionResponse.data.nullifier_seed
      });
    }

    console.warn(`[QoriGateway] Verificación biométrica rechazada para DNI ${dni}.`);
    return res.status(401).json({
      status: 'unverified',
      error: 'La verificación biométrica ha sido rechazada por QoriVision.'
    });

  } catch (error) {
    console.error(`[QoriGateway] Error comunicando con QoriVision:`, error.message);
    const statusCode = error.response ? error.response.status : 401;
    return res.status(statusCode).json({
      error: 'Fallo de autenticación biométrica.',
      details: error.response ? error.response.data : error.message
    });
  }
});

/**
 * ENDPOINT 2: POST /vote/cast
 * Recibe { "nullifier": "...", "ciphertext": "...", "zkp": "..." }.
 * Conecta con el SDK de Hyperledger Fabric y somete la transacción al Chaincode 'QoriChaincode'.
 */
app.post('/vote/cast', async (req, res) => {
  const { nullifier, ciphertext, zkp } = req.body;

  if (!nullifier || !ciphertext || !zkp) {
    return res.status(400).json({
      error: 'Faltan parámetros del voto: nullifier, ciphertext y zkp son obligatorios.'
    });
  }

  try {
    console.log(`[QoriGateway] Conectando con Hyperledger Fabric SDK...`);
    const contract = await getFabricContract();

    console.log(`[QoriGateway] Enviando transacción CastVote a QoriChaincode con nullifier: ${nullifier}`);
    const result = await contract.submitTransaction('CastVote', nullifier, ciphertext, zkp);

    console.log(`[QoriGateway] Voto asentado con éxito en el Ledger.`);
    return res.status(200).json({
      message: 'Voto registrado exitosamente en Hyperledger Fabric.',
      fabricResult: result
    });

  } catch (error) {
    console.error(`[QoriGateway] Error en submitTransaction de Fabric:`, error.message);
    return res.status(500).json({
      error: 'Error al asentar el voto en el Ledger de Fabric.',
      details: error.message
    });
  }
});

/**
 * ENDPOINT 3: GET /tally/result
 * Orquesta el flujo de escrutinio completo:
 * 1. Extrae votos cifrados del Chaincode (evaluateTransaction 'QueryTally').
 * 2. Envía votos a QoriCore (C++) para adición homomórfica.
 * 3. Envía resultado cifrado a QoriKey (Python) con llaves para desencriptar el total.
 * 4. Devuelve el escrutinio final en claro.
 */
app.get('/tally/result', async (req, res) => {
  try {
    console.log(`[QoriGateway] Iniciando orquestación del escrutinio (Tally)...`);

    // Paso 1: Consultar los votos cifrados del Chaincode de Fabric
    console.log(`[QoriGateway] [1/3] Extrayendo votos cifrados de Hyperledger Fabric (QueryTally)...`);
    const contract = await getFabricContract();
    const tallyBuffer = await contract.evaluateTransaction('QueryTally');
    const encryptedVotes = JSON.parse(tallyBuffer.toString());

    console.log(`[QoriGateway] Se extrajeron ${encryptedVotes.length} votos cifrados del Ledger.`);

    // Paso 2: Delegar la suma homomórfica a QoriCore (C++)
    console.log(`[QoriGateway] [2/3] Delegando suma homomórfica a QoriCore (${QORI_CORE_URL})...`);
    const coreResponse = await axios.post(QORI_CORE_URL, {
      votes: encryptedVotes
    }, { timeout: 15000 });

    const encryptedTotal = coreResponse.data.encrypted_total || coreResponse.data;
    console.log(`[QoriGateway] Suma homomórfica completada por QoriCore.`);

    // Paso 3: Delegar el descifrado umbral a QoriKey (Python) simulando tenencia de shares
    console.log(`[QoriGateway] [3/3] Solicitando descifrado de total a QoriKey (${QORI_KEY_URL})...`);
    const simulatedKeyShares = [
      { authority: "ONPE", share: "share_key_authority_1_mock_data" },
      { authority: "JNE",  share: "share_key_authority_2_mock_data" }
    ];

    const keyResponse = await axios.post(QORI_KEY_URL, {
      encrypted_total: encryptedTotal,
      shares: simulatedKeyShares
    }, { timeout: 15000 });

    const finalTally = keyResponse.data.tally || keyResponse.data;

    console.log(`[QoriGateway] Escrutinio final obtenido exitosamente.`);
    return res.status(200).json({
      status: 'success',
      total_votes_processed: encryptedVotes.length,
      encrypted_total: encryptedTotal,
      final_result: finalTally,
      timestamp: new Date().toISOString()
    });

  } catch (error) {
    console.error(`[QoriGateway] Error en la orquestación del escrutinio:`, error.message);
    const statusCode = error.response ? error.response.status : 500;
    return res.status(statusCode).json({
      error: 'Error orquestando el escrutinio final.',
      stage_error: error.response ? error.response.data : error.message
    });
  }
});

// Inicio del servidor
app.listen(PORT, '0.0.0.0', () => {
  console.log(`====================================================`);
  console.log(` QoriGateway iniciado y escuchando en el puerto ${PORT}`);
  console.log(` Orquestador de la red descentralizada Qori activo.`);
  console.log(`====================================================`);
});
EOF

# 4. Generar Dockerfile
echo "[+] Generando Dockerfile..."
cat << 'EOF' > Dockerfile
FROM node:18-alpine

# Directorio de trabajo en el contenedor
WORKDIR /usr/src/app

# Copiar manifiesto de dependencias e instalar
COPY package*.json ./
RUN npm install --production

# Copiar código fuente
COPY server.js ./

# Exponer el puerto del Gateway
EXPOSE 3000

# Ejecutar el Gateway
CMD ["node", "server.js"]
EOF

# 4. Construir y desplegar imagen Docker
echo "[+] Construyendo imagen Docker: qorigateway-image..."
docker build -t qorigateway-image .

echo "[+] Deteniendo y limpiando contenedores previos si existen..."
docker stop qorigateway-app 2>/dev/null || true
docker rm qorigateway-app 2>/dev/null || true

echo "[+] Levantando contenedor qorigateway-app en el puerto 3000..."
docker run -d \
  --name qorigateway-app \
  -p 3000:3000 \
  --restart unless-stopped \
  qorigateway-image

echo "=========================================================="
echo "   QoriGateway ha sido desplegado exitosamente!            "
echo "   El Gateway está listo para orquestar la red virtual.   "
echo "=========================================================="
echo "Endpoints disponibles en http://localhost:3000 :"
echo "  - GET  /health            : Verificación de estado del Gateway"
echo "  - POST /auth/biometric    : Verificación biométrica delegada a QoriVision"
echo "  - POST /vote/cast         : Registro de voto en Hyperledger Fabric (QoriChaincode)"
echo "  - GET  /tally/result      : Escrutinio total (Fabric -> QoriCore -> QoriKey)"
echo "=========================================================="
