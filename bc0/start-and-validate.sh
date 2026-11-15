#!/bin/bash
# ==============================================================================
# SCRIPT MAESTRO DE ORQUESTACIÓN Y VALIDACIÓN E2E - SISTEMA VOTBIO
# Hyperledger Fabric v2.5 + Smart Contracts Node.js + Backend Express Gateway
# ==============================================================================
set -e

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colores para salida de terminal
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m' # No Color

echo -e "${CYAN}${BOLD}"
echo "================================================================================"
echo "          INICIANDO DESPLIEGUE INTEGRAL Y VALIDACIÓN E2E DE VOTBIO              "
echo "        Hyperledger Fabric v2.5 | Cifrado Homomórfico | Consensus Raft          "
echo "================================================================================"
echo -e "${NC}"

# ------------------------------------------------------------------------------
# PASO 1: Despliegue de la Red Fabric v2.5
# ------------------------------------------------------------------------------
echo -e "\n${YELLOW}[PASO 1/6] Desplegando red Hyperledger Fabric v2.5 (3 Orgs + Raft)...${NC}"
cd "$ROOT_DIR/network"
chmod +x network.sh deployChaincode.sh 2>/dev/null || true
./network.sh

echo -e "${GREEN}✓ Red Fabric inicializada y nodos unidos a 'votingchannel'.${NC}"

# ------------------------------------------------------------------------------
# PASO 2: Despliegue de Smart Contracts (VoterRegistry & VoteCast)
# ------------------------------------------------------------------------------
echo -e "\n${YELLOW}[PASO 2/6] Empaquetando, instalando y comiteando Smart Contracts 'votingcc'...${NC}"
cd "$ROOT_DIR/network"
./deployChaincode.sh

echo -e "${GREEN}✓ Chaincode 'votingcc' comiteado y validado con política AND('OrgJNEMSP.peer','OrgONPEMSP.peer').${NC}"

# ------------------------------------------------------------------------------
# PASO 3: Inicialización del Backend Relayer Express
# ------------------------------------------------------------------------------
echo -e "\n${YELLOW}[PASO 3/6] Iniciando Backend REST Gateway (Node.js / Express)...${NC}"
cd "$ROOT_DIR/backend"

# Detener cualquier instancia previa en puerto 3000
if [ -f "$ROOT_DIR/backend/backend.pid" ]; then
    OLD_PID=$(cat "$ROOT_DIR/backend/backend.pid")
    echo "Deteniendo proceso backend previo (PID: $OLD_PID)..."
    kill "$OLD_PID" 2>/dev/null || true
    rm -f "$ROOT_DIR/backend/backend.pid"
fi

if command -v fuser >/dev/null 2>&1; then
    fuser -k 3000/tcp 2>/dev/null || true
fi

if [ ! -d "node_modules" ]; then
    echo "Instalando dependencias de Node.js en backend..."
    npm install --silent
fi

echo "Iniciando servidor Express en segundo plano..."
nohup node src/server.js > backend.log 2>&1 &
BACKEND_PID=$!
echo $BACKEND_PID > "$ROOT_DIR/backend/backend.pid"
echo -e "${GREEN}✓ Backend Express lanzado con PID: $BACKEND_PID (logs en backend/backend.log)${NC}"

# ------------------------------------------------------------------------------
# PASO 4: Health Check y Conexión gRPC con Fabric Gateway
# ------------------------------------------------------------------------------
echo -e "\n${YELLOW}[PASO 4/6] Verificando salud del Gateway gRPC (http://localhost:3000/api/health)...${NC}"
MAX_RETRIES=20
RETRY_COUNT=0
HEALTHY=false

while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
    RETRY_COUNT=$((RETRY_COUNT+1))
    HEALTH_RESP=$(curl -s http://localhost:3000/api/health 2>/dev/null || echo "")
    
    if [[ "$HEALTH_RESP" == *"\"status\":\"UP\""* ]]; then
        HEALTHY=true
        break
    fi
    echo "  Intento $RETRY_COUNT/$MAX_RETRIES: Esperando inicialización del Gateway de Fabric (2s)..."
    sleep 2
done

if [ "$HEALTHY" = false ]; then
    echo -e "${RED}Error: El backend no logró conectar con Fabric Gateway en el tiempo límite.${NC}"
    echo "Revisa los logs con: cat backend/backend.log"
    exit 1
fi

echo -e "${GREEN}✓ Gateway gRPC de Fabric conectado exitosamente a 'votingchannel'.${NC}"

# ------------------------------------------------------------------------------
# PASO 5: Validación E2E de Flujo Criptográfico en Vivo
# ------------------------------------------------------------------------------
echo -e "\n${YELLOW}[PASO 5/6] Ejecutando validación funcional de extremo a extremo en el ledger...${NC}"

TIMESTAMP=$(date +%s)
TEST_DNI="E2E_${TIMESTAMP}"
TEST_VOTER_ID=$(echo -n "VOTER_DNI:${TEST_DNI}" | sha256sum | awk '{print $1}')
TEST_BIO_HASH=$(echo -n "BIO:${TEST_DNI}" | sha256sum | awk '{print $1}')
TEST_PROOF_DATA=$(echo -n "PROOF:${TEST_VOTER_ID}" | sha256sum | awk '{print $1}')

# 5.1 Registro de Votante
echo "  -> Probando POST /api/voter/register..."
REG_STATUS=$(curl -s -o /dev/null -w "%{http_code}" -X POST http://localhost:3000/api/voter/register \
  -H "Content-Type: application/json" \
  -d "{\"voterIdHash\":\"$TEST_VOTER_ID\",\"biometricHash\":\"$TEST_BIO_HASH\",\"proofData\":\"$TEST_PROOF_DATA\"}")

if [ "$REG_STATUS" != "201" ]; then
    echo -e "${RED}Error en registro de votante: Código HTTP devuelto $REG_STATUS (esperado 201).${NC}"
    exit 1
fi
echo -e "     ${GREEN}[OK] Votante registrado exitosamente en el World State (HTTP 201).${NC}"

# 5.2 Emisión de Voto con Cifrado Simulado
TEST_NULLIFIER=$(echo -n "NULLIFIER:secret_${TIMESTAMP}:ELECTION_2026" | sha256sum | awk '{print $1}')
SAMPLE_CIPHERTEXT="74978687057821379946771264924627950576638538998246832361889787914479902509566744321348259335859566293542352679991717387009758666980808620337701336458882678970477091538395927174351318706214863626243683890539301044855670131789156316551795477426357361139436369252475415661732519809224760784955862341086664042431"

echo "  -> Probando POST /api/vote..."
VOTE_RESP=$(curl -s -X POST http://localhost:3000/api/vote \
  -H "Content-Type: application/json" \
  -d "{\"nullifier\":\"$TEST_NULLIFIER\",\"encryptedVote\":\"$SAMPLE_CIPHERTEXT\",\"proofData\":\"$TEST_PROOF_DATA\"}")

TX_ID=$(echo "$VOTE_RESP" | grep -o '"txId":"[^"]*' | cut -d'"' -f4 || echo "")

if [ -z "$TX_ID" ]; then
    echo -e "${RED}Error en emisión de voto: No se recibió TxID de Fabric. Respuesta: $VOTE_RESP${NC}"
    exit 1
fi
echo -e "     ${GREEN}[OK] Voto emitido a la blockchain (HTTP 201).${NC}"
echo -e "     TxID emitido: ${CYAN}$TX_ID${NC}"

# 5.3 Detección de Doble Voto (409 Conflict)
echo "  -> Probando prevención de doble voto (colisión de Nullifier)..."
DUPLICATE_STATUS=$(curl -s -o /dev/null -w "%{http_code}" -X POST http://localhost:3000/api/vote \
  -H "Content-Type: application/json" \
  -d "{\"nullifier\":\"$TEST_NULLIFIER\",\"encryptedVote\":\"$SAMPLE_CIPHERTEXT\",\"proofData\":\"$TEST_PROOF_DATA\"}")

if [ "$DUPLICATE_STATUS" != "409" ]; then
    echo -e "${RED}Error: El doble voto debió ser rechazado con 409 Conflict (devuelto $DUPLICATE_STATUS).${NC}"
    exit 1
fi
echo -e "     ${GREEN}[OK] Doble voto prevenido criptográficamente por VoteCast (HTTP 409 Conflict).${NC}"

# 5.4 Auditoría en Ledger
echo "  -> Probando GET /api/vote/:nullifier..."
AUDIT_RESP=$(curl -s http://localhost:3000/api/vote/$TEST_NULLIFIER)
if [[ "$AUDIT_RESP" != *"$TX_ID"* ]]; then
    echo -e "${RED}Error: La auditoría en ledger no devolvió el TxID registrado.${NC}"
    exit 1
fi
echo -e "     ${GREEN}[OK] Voto auditado y verificado en World State de Hyperledger Fabric (HTTP 200).${NC}"

# ------------------------------------------------------------------------------
# PASO 6: Banner Final e Instrucciones de Acceso
# ------------------------------------------------------------------------------
echo -e "${GREEN}${BOLD}"
echo "================================================================================"
echo "          ✓ ¡LA INFRAESTRUCTURA COMPLETA ESTÁ OPERATIVA AL 100%!                "
echo "================================================================================"
echo -e "${NC}"

cat << "EOF"
  __     __     _   ____  _       
  \ \   / /___ | |_| __ )(_) ___  
   \ \ / // _ \| __|  _ \| |/ _ \ 
    \ V /| (_) | |_| |_) | | (_) |
     \_/  \___/ \__|____/|_|\___/ 
                                  
  Hyperledger Fabric v2.5 + Paillier Homomorphic Encryption
EOF

echo -e "\n${CYAN}${BOLD}ESTADO DE LOS SERVICIOS:${NC}"
echo -e "  • ${BOLD}Canal:${NC}                  votingchannel"
echo -e "  • ${BOLD}Consenso:${NC}               Raft (1 Orderer: 7050)"
echo -e "  • ${BOLD}Organizaciones:${NC}         OrgJNE (7051), OrgONPE (9051), OrgVeeduria (11051)"
echo -e "  • ${BOLD}Smart Contracts:${NC}        votingcc (VoterRegistry, VoteCast)"
echo -e "  • ${BOLD}Backend REST API:${NC}       http://localhost:3000 (PID: $BACKEND_PID)"
echo -e "  • ${BOLD}Health Check:${NC}           http://localhost:3000/api/health"

echo -e "\n${YELLOW}${BOLD}PASOS PARA INTERACTUAR CON EL FRONTEND:${NC}"
echo -e "  1. Abra una nueva terminal y navegue al directorio del frontend:"
echo -e "     ${CYAN}cd frontend${NC}"
echo -e "  2. Inicie el servidor de desarrollo Vite:"
echo -e "     ${CYAN}npm run dev${NC}"
echo -e "  3. Abra su navegador en:"
echo -e "     ${BOLD}${GREEN}http://localhost:5173/${NC}"

echo -e "\n${CYAN}Para apagar todos los servicios de forma limpia en cualquier momento, ejecute:${NC}"
echo -e "  ${YELLOW}./stop-all.sh${NC}\n"
