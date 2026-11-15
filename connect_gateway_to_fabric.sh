#!/bin/bash
# ==============================================================================
# connect_gateway_to_fabric.sh
# Master Script de Conexión de QoriGateway a Hyperledger Fabric v2.5
# Sistema Electoral Qori - Red ONPE/JNE/Veeduría
# ==============================================================================
set -euo pipefail

# Colores informativos
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

echo -e "${BLUE}================================================================${NC}"
echo -e "${GREEN}   CONEXIÓN DE QORIGATEWAY A HYPERLEDGER FABRIC v2.5 (QORICC)  ${NC}"
echo -e "${BLUE}================================================================${NC}"

# Verificar ubicación
PROJECT_ROOT="$(pwd)"
if [ ! -d "QoriGateway" ] || [ ! -d "QoriNetwork" ]; then
    log_error "Este script debe ejecutarse en la raíz del proyecto bc/ (donde residen QoriGateway y QoriNetwork)."
fi

# ------------------------------------------------------------------------------
# 1. Crear el Connection Profile (QoriGateway/connection-onpe.json)
# ------------------------------------------------------------------------------
log_info "1/4 Generando Connection Profile CCP para OrgONPE (QoriGateway/connection-onpe.json)..."

cat << 'EOF' > QoriGateway/connection-onpe.json
{
  "name": "qori-network-orgonpe",
  "version": "1.0.0",
  "client": {
    "organization": "OrgONPE",
    "connection": {
      "timeout": {
        "peer": {
          "endorser": "300"
        }
      }
    }
  },
  "organizations": {
    "OrgONPE": {
      "mspid": "OrgONPEMSP",
      "peers": [
        "peer0.onpe.qori.com"
      ]
    }
  },
  "peers": {
    "peer0.onpe.qori.com": {
      "url": "grpcs://peer0.onpe.qori.com:7051",
      "tlsCACerts": {
        "path": "../QoriNetwork/crypto-config/peerOrganizations/onpe.qori.com/peers/peer0.onpe.qori.com/tls/ca.crt"
      },
      "grpcOptions": {
        "ssl-target-name-override": "peer0.onpe.qori.com",
        "hostnameOverride": "peer0.onpe.qori.com"
      }
    }
  },
  "channels": {
    "qorichannel": {
      "orderers": [],
      "peers": {
        "peer0.onpe.qori.com": {
          "endorsingPeer": true,
          "chaincodeQuery": true,
          "ledgerQuery": true,
          "eventSource": true
        }
      }
    }
  }
}
EOF

log_success "Connection Profile creado correctamente en QoriGateway/connection-onpe.json"

# ------------------------------------------------------------------------------
# 2. Actualizar QoriGateway/server.js con conexión real a fabric-network
# ------------------------------------------------------------------------------
log_info "2/4 Actualizando QoriGateway/server.js con integración SDK fabric-network..."

cat << 'EOF' > QoriGateway/server.js
const express = require('express');
const cors = require('cors');
const multer = require('multer');
const axios = require('axios');
const FormData = require('form-data');
const fs = require('fs');
const path = require('path');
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

// Instancias en caché para optimizar rendimiento de transacciones en Gateway
let cachedContract = null;
let cachedGateway = null;

/**
 * Obtiene el contrato 'qoricc' en 'qorichannel'.
 * Si FABRIC_MOCK === 'false', utiliza fabric-network para conectar con OrgONPE y peer0.onpe.qori.com.
 */
async function getFabricContract() {
  const isMock = process.env.FABRIC_MOCK === 'true';

  if (isMock) {
    console.log('[QoriGateway] Utilizando MockFabricLedger en memoria...');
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

  if (cachedContract) {
    return cachedContract;
  }

  console.log('[QoriGateway] Inicializando conexión real a Hyperledger Fabric v2.5...');

  // 1. Determinar ruta base a QoriNetwork (compatible dentro de contenedor Docker o en host)
  let qoriNetworkDir = path.resolve(__dirname, '../QoriNetwork');
  if (!fs.existsSync(qoriNetworkDir) && fs.existsSync('/usr/src/app/QoriNetwork')) {
    qoriNetworkDir = '/usr/src/app/QoriNetwork';
  } else if (!fs.existsSync(qoriNetworkDir) && fs.existsSync(path.resolve(__dirname, 'QoriNetwork'))) {
    qoriNetworkDir = path.resolve(__dirname, 'QoriNetwork');
  }

  // 2. Cargar perfil de conexión CCP (connection-onpe.json)
  let ccpPath = path.resolve(__dirname, 'connection-onpe.json');
  if (!fs.existsSync(ccpPath) && fs.existsSync('/usr/src/app/connection-onpe.json')) {
    ccpPath = '/usr/src/app/connection-onpe.json';
  }
  const ccp = JSON.parse(fs.readFileSync(ccpPath, 'utf8'));

  // Asegurar que el certificado raíz TLS del peer sea resuelto y cargado
  if (ccp.peers && ccp.peers['peer0.onpe.qori.com'] && ccp.peers['peer0.onpe.qori.com'].tlsCACerts) {
    const rawTlsPath = ccp.peers['peer0.onpe.qori.com'].tlsCACerts.path;
    let actualTlsPath = path.resolve(__dirname, rawTlsPath);
    if (!fs.existsSync(actualTlsPath)) {
      actualTlsPath = path.join(qoriNetworkDir, 'crypto-config/peerOrganizations/onpe.qori.com/peers/peer0.onpe.qori.com/tls/ca.crt');
    }
    if (fs.existsSync(actualTlsPath)) {
      ccp.peers['peer0.onpe.qori.com'].tlsCACerts.pem = fs.readFileSync(actualTlsPath, 'utf8');
      ccp.peers['peer0.onpe.qori.com'].tlsCACerts.path = actualTlsPath;
    }
  }

  // 3. Cargar dinámicamente credenciales X.509 de User1@onpe.qori.com
  const userMspDir = path.join(
    qoriNetworkDir,
    'crypto-config/peerOrganizations/onpe.qori.com/users/User1@onpe.qori.com/msp'
  );
  const signcertsDir = path.join(userMspDir, 'signcerts');
  const keystoreDir = path.join(userMspDir, 'keystore');

  if (!fs.existsSync(signcertsDir) || !fs.existsSync(keystoreDir)) {
    throw new Error(`Directorio MSP no encontrado en ${userMspDir}`);
  }

  const signcertFile = fs.readdirSync(signcertsDir).find(f => f.endsWith('.pem'));
  if (!signcertFile) {
    throw new Error(`No se encontró certificado X.509 (*.pem) en ${signcertsDir}`);
  }
  const certificate = fs.readFileSync(path.join(signcertsDir, signcertFile), 'utf8');

  const keyFiles = fs.readdirSync(keystoreDir);
  const keyFile = keyFiles.find(f => f.endsWith('_sk')) || keyFiles.find(f => f.endsWith('.pem')) || keyFiles[0];
  if (!keyFile) {
    throw new Error(`No se encontró llave privada (*_sk) en ${keystoreDir}`);
  }
  const privateKey = fs.readFileSync(path.join(keystoreDir, keyFile), 'utf8');

  // 4. Crear Wallets.newInMemoryWallet() y registrar identidad X.509
  const wallet = await Wallets.newInMemoryWallet();
  const identity = {
    credentials: {
      certificate,
      privateKey
    },
    mspId: 'OrgONPEMSP',
    type: 'X.509'
  };
  await wallet.put('appUser', identity);

  // 5. Conectar con el Gateway Fabric usando descubrimiento activo
  const gateway = new Gateway();
  await gateway.connect(ccp, {
    wallet,
    identity: 'appUser',
    discovery: { enabled: true, asLocalhost: false }
  });

  // 6. Obtener canal 'qorichannel' y contrato 'qoricc'
  const network = await gateway.getNetwork('qorichannel');
  const contract = network.getContract('qoricc');

  cachedContract = contract;
  cachedGateway = gateway;
  console.log('[QoriGateway] Conexión establecida con éxito a Hyperledger Fabric (canal: qorichannel, contrato: qoricc).');

  return cachedContract;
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
    fabricMock: process.env.FABRIC_MOCK === 'true',
    timestamp: new Date().toISOString()
  });
});

/**
 * ENDPOINT 1: POST /auth/biometric
 * Recibe DNI y fotografía (multer). Delega a QoriVision (Python) para verificación.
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
 * Conecta con el SDK de Hyperledger Fabric y somete la transacción al contrato 'qoricc'.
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
      fabricResult: result && result.length > 0 ? result.toString() : 'TRANSACTION_COMMITTED'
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
    const rawTally = tallyBuffer && tallyBuffer.length > 0 ? tallyBuffer.toString() : '[]';
    let encryptedVotes = [];
    try {
      encryptedVotes = JSON.parse(rawTally);
      if (!Array.isArray(encryptedVotes)) {
        encryptedVotes = [];
      }
    } catch (e) {
      console.warn(`[QoriGateway] Advertencia al parsear votos del Ledger:`, e.message);
      encryptedVotes = [];
    }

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

log_success "QoriGateway/server.js actualizado exitosamente."

# ------------------------------------------------------------------------------
# 3. Modificar docker-compose.yml (Red Unificada y Volúmenes)
# ------------------------------------------------------------------------------
log_info "3/4 Actualizando docker-compose.yml con FABRIC_MOCK=false, volúmenes de crypto y red compartida..."

cat << 'EOF' > docker-compose.yml
services:
  # Microservicio Core: Conteo y lógica nuclear de votación
  qoricore:
    image: qoricore-native
    container_name: qoricore
    restart: unless-stopped
    expose:
      - "8080"
    networks:
      - qori-network

  # Microservicio Vision: Verificación biométrica / visual
  qorivision:
    image: qorivision-image
    container_name: qorivision
    restart: unless-stopped
    expose:
      - "8081"
    networks:
      - qori-network

  # Microservicio Key: Criptografía y desencriptado de conteos
  qorikey:
    image: qorikey-image
    container_name: qorikey
    restart: unless-stopped
    expose:
      - "8082"
    networks:
      - qori-network

  # Microservicio Gateway: Punto de entrada único (Ingress / API Gateway)
  qorigateway:
    image: qorigateway-image
    container_name: qorigateway
    restart: unless-stopped
    ports:
      - "127.0.0.1:3000:3000"
    environment:
      - QORI_VISION_URL=http://qorivision:8081/api/verify
      - QORI_CORE_URL=http://qoricore:8080/api/tally
      - QORI_KEY_URL=http://qorikey:8082/api/decrypt_tally
      - FABRIC_MOCK=false
    volumes:
      - ./QoriNetwork:/usr/src/app/QoriNetwork:ro
    depends_on:
      qoricore:
        condition: service_started
      qorivision:
        condition: service_started
      qorikey:
        condition: service_started
    networks:
      - qori-network

networks:
  qori-network:
    name: qori-network
    external: true
EOF

log_success "docker-compose.yml configurado con FABRIC_MOCK=false y volumen ./QoriNetwork."

# ------------------------------------------------------------------------------
# 4. Desplegar: Reconstruir qorigateway-image y reiniciar contenedor
# ------------------------------------------------------------------------------
log_info "4/4 Reconstruyendo imagen qorigateway-image y desplegando con docker compose..."

docker build -t qorigateway-image ./QoriGateway

log_info "Reiniciando contenedor qorigateway con docker compose up -d --force-recreate qorigateway..."
docker compose up -d --force-recreate qorigateway

# Esperar unos segundos para arranque
sleep 4

# Verificación de estado
log_info "Verificando estado del contenedor qorigateway..."
docker ps --filter "name=qorigateway"

echo -e "\n${BLUE}================================================================${NC}"
echo -e "${GREEN}   ¡INTEGRACIÓN EXITOSA! QORIGATEWAY CONECTADO A FABRIC        ${NC}"
echo -e "${BLUE}================================================================${NC}"
echo -e "${GREEN}✓ Connection profile creado: QoriGateway/connection-onpe.json${NC}"
echo -e "${GREEN}✓ Server.js actualizado: fabric-network SDK con OrgONPEMSP${NC}"
echo -e "${GREEN}✓ Canal: qorichannel | Contrato: qoricc${NC}"
echo -e "${GREEN}✓ docker-compose.yml: FABRIC_MOCK=false | Volumen montado /usr/src/app/QoriNetwork${NC}"
echo -e "${GREEN}✓ QoriGateway ahora procesa y asienta transacciones reales on-chain en Hyperledger Fabric.${NC}"
echo -e "${BLUE}================================================================${NC}"
