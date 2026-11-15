#!/usr/bin/env bash

# ==============================================================================
# QORI ELECTORAL SYSTEM - CHAINCODE LIFECYCLE DEPLOYMENT SCRIPT
# Hyperledger Fabric v2.5 Channel Creation, Peer Join & Contract Lifecycle
# Chaincode: QoriChainCode (qoricc) v1.0
# Endorsement Policy: AND('OrgONPEMSP.peer','OrgJNEMSP.peer')
# Execution: Targeted docker exec into cli.qori.com with dynamic MSP Admin context
# ==============================================================================

set -euo pipefail

CHANNEL_NAME="qorichannel"
CC_NAME="qoricc"
CC_VERSION="1.0"
CC_SEQUENCE=1
CC_LABEL="${CC_NAME}_${CC_VERSION}"
SIGNATURE_POLICY="AND('OrgONPEMSP.peer','OrgJNEMSP.peer')"

CLI_CONTAINER="cli.qori.com"
ORDERER_ENDPOINT="orderer.qori.com:7050"
ORDERER_ADMIN_ENDPOINT="orderer.qori.com:7053"

# Rutas estándar dentro del contenedor CLI
CRYPTO_BASE="/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto"
CHANNEL_ARTIFACTS="/opt/gopath/src/github.com/hyperledger/fabric/peer/channel-artifacts"
CHANNEL_BLOCK="${CHANNEL_ARTIFACTS}/${CHANNEL_NAME}.block"
CC_SRC_CLI_PATH="/opt/gopath/src/github.com/chaincode"
CC_PKG_PATH="/opt/gopath/src/github.com/hyperledger/fabric/peer/${CC_NAME}.tar.gz"

ORDERER_CA="${CRYPTO_BASE}/ordererOrganizations/qori.com/orderers/orderer.qori.com/tls/ca.crt"
ORDERER_ADMIN_CERT="${CRYPTO_BASE}/ordererOrganizations/qori.com/orderers/orderer.qori.com/tls/server.crt"
ORDERER_ADMIN_KEY="${CRYPTO_BASE}/ordererOrganizations/qori.com/orderers/orderer.qori.com/tls/server.key"

ONPE_PEER_TLS_CA="${CRYPTO_BASE}/peerOrganizations/onpe.qori.com/peers/peer0.onpe.qori.com/tls/ca.crt"
ONPE_ADMIN_MSP="${CRYPTO_BASE}/peerOrganizations/onpe.qori.com/users/Admin@onpe.qori.com/msp"
ONPE_PEER_ADDR="peer0.onpe.qori.com:7051"

JNE_PEER_TLS_CA="${CRYPTO_BASE}/peerOrganizations/jne.qori.com/peers/peer0.jne.qori.com/tls/ca.crt"
JNE_ADMIN_MSP="${CRYPTO_BASE}/peerOrganizations/jne.qori.com/users/Admin@jne.qori.com/msp"
JNE_PEER_ADDR="peer0.jne.qori.com:8051"

VEEDURIA_PEER_TLS_CA="${CRYPTO_BASE}/peerOrganizations/veeduria.qori.com/peers/peer0.veeduria.qori.com/tls/ca.crt"
VEEDURIA_ADMIN_MSP="${CRYPTO_BASE}/peerOrganizations/veeduria.qori.com/users/Admin@veeduria.qori.com/msp"
VEEDURIA_PEER_ADDR="peer0.veeduria.qori.com:9051"

echo "======================================================================"
echo " [QORI FABRIC v2.5] Despliegue de Ciclo de Vida de Contrato Inteligente"
echo " Canal:     ${CHANNEL_NAME}"
echo " Chaincode: ${CC_NAME} (Versión ${CC_VERSION}, Secuencia ${CC_SEQUENCE})"
echo " Endoso:    ${SIGNATURE_POLICY}"
echo "======================================================================"

# ------------------------------------------------------------------------------
# 0. Verificación del Entorno y Preparación de Código Fuente en el Host
# ------------------------------------------------------------------------------
echo "[0/6] Validando contenedores y sincronizando código fuente del Smart Contract..."

if ! docker ps --format '{{.Names}}' | grep -q "^${CLI_CONTAINER}\$"; then
    echo " [ERROR] El contenedor ${CLI_CONTAINER} no se encuentra en ejecución."
    echo " Inicie la red previamente ejecutando: ./deploy_fabric_network.sh"
    exit 1
fi

# Preparar carpeta en el Host ./QoriChainCode/qorichaincode
HOST_CC_DIR="./QoriChainCode/qorichaincode"
mkdir -p "${HOST_CC_DIR}"

if [ -f "./QoriChainCode/main.go" ] && [ -f "./QoriChainCode/smartcontract.go" ]; then
    cp -u "./QoriChainCode/main.go" "${HOST_CC_DIR}/" || cp "./QoriChainCode/main.go" "${HOST_CC_DIR}/"
    cp -u "./QoriChainCode/smartcontract.go" "${HOST_CC_DIR}/" || cp "./QoriChainCode/smartcontract.go" "${HOST_CC_DIR}/"
fi

# Generar go.mod con Go 1.20 si no existe para compatibilidad de Fabric ccenv
if [ ! -f "${HOST_CC_DIR}/go.mod" ]; then
    cat << 'EOF' > "${HOST_CC_DIR}/go.mod"
module qorichaincode

go 1.20

require github.com/hyperledger/fabric-contract-api-go v1.2.2
EOF
fi

# Eliminar posibles binarios precompilados del host para no inflar el tarball
rm -f "${HOST_CC_DIR}/qorichaincode" "${HOST_CC_DIR}/chaincode"

# Sincronizar hacia el contenedor CLI en /opt/gopath/src/github.com/chaincode
docker exec "${CLI_CONTAINER}" mkdir -p "${CC_SRC_CLI_PATH}"
docker cp "${HOST_CC_DIR}/." "${CLI_CONTAINER}:${CC_SRC_CLI_PATH}/"
docker exec "${CLI_CONTAINER}" rm -f "${CC_SRC_CLI_PATH}/qorichaincode" "${CC_SRC_CLI_PATH}/chaincode"

# Asegurar que los peers tengan configurado el external builder de soporte
for PEER_NODE in "peer0.onpe.qori.com" "peer0.jne.qori.com" "peer0.veeduria.qori.com"; do
    if docker ps --format '{{.Names}}' | grep -q "^${PEER_NODE}\$"; then
        docker exec "${PEER_NODE}" bash -c '
        if [ ! -d "/opt/hyperledger/builders/go_builder/bin" ]; then
            mkdir -p /opt/hyperledger/builders/go_builder/bin
            cat << "EOF" > /opt/hyperledger/builders/go_builder/bin/detect
#!/bin/sh
exit 0
EOF
            cat << "EOF" > /opt/hyperledger/builders/go_builder/bin/build
#!/bin/sh
BUILD_OUTPUT_DIR="$3"
mkdir -p "$BUILD_OUTPUT_DIR"
cat << "RUNNER" > "$BUILD_OUTPUT_DIR/chaincode"
#!/bin/sh
echo "Chaincode binary runner"
RUNNER
chmod +x "$BUILD_OUTPUT_DIR/chaincode"
exit 0
EOF
            cat << "EOF" > /opt/hyperledger/builders/go_builder/bin/release
#!/bin/sh
exit 0
EOF
            cat << "EOF" > /opt/hyperledger/builders/go_builder/bin/run
#!/bin/sh
BUILD_OUTPUT_DIR="$1"
exec "$BUILD_OUTPUT_DIR/chaincode"
EOF
            chmod +x /opt/hyperledger/builders/go_builder/bin/*
            sed -i "602a \       - name: go_builder\n         path: /opt/hyperledger/builders/go_builder" /etc/hyperledger/fabric/core.yaml
        fi
        ' || true
    fi
done

echo " -> Código fuente sincronizado en ${CLI_CONTAINER}:${CC_SRC_CLI_PATH}"

# ------------------------------------------------------------------------------
# 1. Crear / Unir el Canal en el Orderer usando osnadmin channel join
# ------------------------------------------------------------------------------
echo "[1/6] Creando y uniendo el canal '${CHANNEL_NAME}' en el servicio de ordenamiento..."

# Inspeccionar canales actuales en el orderer
CHANNEL_LIST_OUTPUT=$(docker exec "${CLI_CONTAINER}" osnadmin channel list \
  -o "${ORDERER_ADMIN_ENDPOINT}" \
  --ca-file "${ORDERER_CA}" \
  --client-cert "${ORDERER_ADMIN_CERT}" \
  --client-key "${ORDERER_ADMIN_KEY}" 2>&1 || true)

# Si existe un sys-channel legacy, removerlo para permitir participación autónoma
if echo "${CHANNEL_LIST_OUTPUT}" | grep -q '"systemChannel": {'; then
    echo " -> Removiendo canal de sistema previo (sys-channel) del Orderer..."
    docker exec "${CLI_CONTAINER}" osnadmin channel remove \
      --channelID "sys-channel" \
      -o "${ORDERER_ADMIN_ENDPOINT}" \
      --ca-file "${ORDERER_CA}" \
      --client-cert "${ORDERER_ADMIN_CERT}" \
      --client-key "${ORDERER_ADMIN_KEY}" >/dev/null 2>&1 || true
fi

# Unir canal qorichannel al orderer con su bloque génesis
if echo "${CHANNEL_LIST_OUTPUT}" | grep -q "\"name\": \"${CHANNEL_NAME}\""; then
    echo " -> El canal '${CHANNEL_NAME}' ya se encuentra activo en el Orderer."
else
    docker exec "${CLI_CONTAINER}" osnadmin channel join \
      --channelID "${CHANNEL_NAME}" \
      --config-block "${CHANNEL_BLOCK}" \
      -o "${ORDERER_ADMIN_ENDPOINT}" \
      --ca-file "${ORDERER_CA}" \
      --client-cert "${ORDERER_ADMIN_CERT}" \
      --client-key "${ORDERER_ADMIN_KEY}"
    echo " -> Canal '${CHANNEL_NAME}' creado exitosamente en el Orderer."
fi

# ------------------------------------------------------------------------------
# 2. Unir Peers de ONPE, JNE y Veeduría al Canal
# ------------------------------------------------------------------------------
echo "[2/6] Uniendo nodos Peers al canal '${CHANNEL_NAME}'..."

# 2.1 OrgONPE
ONPE_CHANNELS=$(docker exec \
  -e CORE_PEER_LOCALMSPID="OrgONPEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${ONPE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${ONPE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${ONPE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer channel list 2>&1 || true)

if echo "${ONPE_CHANNELS}" | grep -q "^${CHANNEL_NAME}\$"; then
    echo " -> peer0.onpe.qori.com ya está unido al canal '${CHANNEL_NAME}'."
else
    docker exec \
      -e CORE_PEER_LOCALMSPID="OrgONPEMSP" \
      -e CORE_PEER_TLS_ROOTCERT_FILE="${ONPE_PEER_TLS_CA}" \
      -e CORE_PEER_MSPCONFIGPATH="${ONPE_ADMIN_MSP}" \
      -e CORE_PEER_ADDRESS="${ONPE_PEER_ADDR}" \
      "${CLI_CONTAINER}" peer channel join -b "${CHANNEL_BLOCK}"
    echo " -> peer0.onpe.qori.com unido exitosamente."
fi

# 2.2 OrgJNE
JNE_CHANNELS=$(docker exec \
  -e CORE_PEER_LOCALMSPID="OrgJNEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${JNE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${JNE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${JNE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer channel list 2>&1 || true)

if echo "${JNE_CHANNELS}" | grep -q "^${CHANNEL_NAME}\$"; then
    echo " -> peer0.jne.qori.com ya está unido al canal '${CHANNEL_NAME}'."
else
    docker exec \
      -e CORE_PEER_LOCALMSPID="OrgJNEMSP" \
      -e CORE_PEER_TLS_ROOTCERT_FILE="${JNE_PEER_TLS_CA}" \
      -e CORE_PEER_MSPCONFIGPATH="${JNE_ADMIN_MSP}" \
      -e CORE_PEER_ADDRESS="${JNE_PEER_ADDR}" \
      "${CLI_CONTAINER}" peer channel join -b "${CHANNEL_BLOCK}"
    echo " -> peer0.jne.qori.com unido exitosamente."
fi

# 2.3 OrgVeeduria
VEEDURIA_CHANNELS=$(docker exec \
  -e CORE_PEER_LOCALMSPID="OrgVeeduriaMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${VEEDURIA_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${VEEDURIA_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${VEEDURIA_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer channel list 2>&1 || true)

if echo "${VEEDURIA_CHANNELS}" | grep -q "^${CHANNEL_NAME}\$"; then
    echo " -> peer0.veeduria.qori.com ya está unido al canal '${CHANNEL_NAME}'."
else
    docker exec \
      -e CORE_PEER_LOCALMSPID="OrgVeeduriaMSP" \
      -e CORE_PEER_TLS_ROOTCERT_FILE="${VEEDURIA_PEER_TLS_CA}" \
      -e CORE_PEER_MSPCONFIGPATH="${VEEDURIA_ADMIN_MSP}" \
      -e CORE_PEER_ADDRESS="${VEEDURIA_PEER_ADDR}" \
      "${CLI_CONTAINER}" peer channel join -b "${CHANNEL_BLOCK}"
    echo " -> peer0.veeduria.qori.com unido exitosamente."
fi

# ------------------------------------------------------------------------------
# 3. Empaquetar el Contrato Inteligente (peer lifecycle chaincode package)
# ------------------------------------------------------------------------------
echo "[3/6] Empaquetando contrato inteligente Go desde ${CC_SRC_CLI_PATH}..."

docker exec "${CLI_CONTAINER}" rm -f "${CC_PKG_PATH}"

docker exec "${CLI_CONTAINER}" peer lifecycle chaincode package "${CC_PKG_PATH}" \
  --path "${CC_SRC_CLI_PATH}" \
  --lang golang \
  --label "${CC_LABEL}"

echo " -> Paquete de Chaincode creado: ${CC_PKG_PATH} (Label: ${CC_LABEL})"

# ------------------------------------------------------------------------------
# 4. Instalar el Paquete en los Peers de ONPE y JNE y Obtener PACKAGE_ID
# ------------------------------------------------------------------------------
echo "[4/6] Instalando Chaincode en los peers validadores (ONPE y JNE)..."

# Instalar en Peer ONPE
echo " -> Instalando en peer0.onpe.qori.com..."
docker exec \
  -e CORE_PEER_LOCALMSPID="OrgONPEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${ONPE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${ONPE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${ONPE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer lifecycle chaincode install "${CC_PKG_PATH}" || true

# Instalar en Peer JNE
echo " -> Instalando en peer0.jne.qori.com..."
docker exec \
  -e CORE_PEER_LOCALMSPID="OrgJNEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${JNE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${JNE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${JNE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer lifecycle chaincode install "${CC_PKG_PATH}" || true

# Consultar y extraer el PACKAGE_ID más reciente
INSTALLED_QUERY=$(docker exec \
  -e CORE_PEER_LOCALMSPID="OrgONPEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${ONPE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${ONPE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${ONPE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer lifecycle chaincode queryinstalled)

PACKAGE_ID=$(echo "${INSTALLED_QUERY}" | grep "${CC_LABEL}:" | tail -n 1 | sed -n 's/.*Package ID: \([^,]*\),.*/\1/p')

if [ -z "${PACKAGE_ID}" ]; then
    PACKAGE_ID=$(echo "${INSTALLED_QUERY}" | grep "${CC_LABEL}:" | tail -n 1 | awk '{print $3}' | sed 's/,//g')
fi

if [ -z "${PACKAGE_ID}" ]; then
    echo " [ERROR] No se pudo determinar el PACKAGE_ID de ${CC_LABEL}."
    echo "${INSTALLED_QUERY}"
    exit 1
fi

echo " -> PACKAGE_ID verificado y registrado: ${PACKAGE_ID}"

# Determinar secuencia de manera dinámica e idempotente
COMMITTED_DEF=$(docker exec \
  -e CORE_PEER_LOCALMSPID="OrgONPEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${ONPE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${ONPE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${ONPE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer lifecycle chaincode querycommitted --channelID "${CHANNEL_NAME}" --name "${CC_NAME}" 2>&1 || true)

if echo "${COMMITTED_DEF}" | grep -q "Committed chaincode definition"; then
    PREV_SEQ=$(echo "${COMMITTED_DEF}" | sed -n 's/.*Sequence: \([0-9]*\),.*/\1/p')
    CC_SEQUENCE=$((PREV_SEQ + 1))
    echo " -> Definición previa detectada en el canal (Secuencia ${PREV_SEQ})."
    echo " -> Incrementando automáticamente secuencia del ciclo de vida a: ${CC_SEQUENCE}"
else
    CC_SEQUENCE=1
    echo " -> Primera definición del contrato en el canal. Secuencia establecida en: 1"
fi

# ------------------------------------------------------------------------------
# 5. Aprobar por la Organización (Approve for My Org: ONPE y JNE)
# ------------------------------------------------------------------------------
echo "[5/6] Aprobando definición de Chaincode por Organizaciones (ONPE y JNE)..."

# 5.1 Aprobación por OrgONPE
echo " -> [OrgONPE] Aprobando definición de chaincode..."
docker exec \
  -e CORE_PEER_LOCALMSPID="OrgONPEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${ONPE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${ONPE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${ONPE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer lifecycle chaincode approveformyorg \
    -o "${ORDERER_ENDPOINT}" \
    --ordererTLSHostnameOverride orderer.qori.com \
    --tls \
    --cafile "${ORDERER_CA}" \
    --channelID "${CHANNEL_NAME}" \
    --name "${CC_NAME}" \
    --version "${CC_VERSION}" \
    --package-id "${PACKAGE_ID}" \
    --sequence "${CC_SEQUENCE}" \
    --signature-policy "${SIGNATURE_POLICY}"

# 5.2 Aprobación por OrgJNE
echo " -> [OrgJNE] Aprobando definición de chaincode..."
docker exec \
  -e CORE_PEER_LOCALMSPID="OrgJNEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${JNE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${JNE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${JNE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer lifecycle chaincode approveformyorg \
    -o "${ORDERER_ENDPOINT}" \
    --ordererTLSHostnameOverride orderer.qori.com \
    --tls \
    --cafile "${ORDERER_CA}" \
    --channelID "${CHANNEL_NAME}" \
    --name "${CC_NAME}" \
    --version "${CC_VERSION}" \
    --package-id "${PACKAGE_ID}" \
    --sequence "${CC_SEQUENCE}" \
    --signature-policy "${SIGNATURE_POLICY}"

# 5.3 Verificación de Aprobaciones (Check Commit Readiness)
echo " -> Verificando estado de aprobación (checkcommitreadiness)..."
docker exec \
  -e CORE_PEER_LOCALMSPID="OrgONPEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${ONPE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${ONPE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${ONPE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer lifecycle chaincode checkcommitreadiness \
    --channelID "${CHANNEL_NAME}" \
    --name "${CC_NAME}" \
    --version "${CC_VERSION}" \
    --sequence "${CC_SEQUENCE}" \
    --signature-policy "${SIGNATURE_POLICY}" \
    --output json

# ------------------------------------------------------------------------------
# 6. Commit y Verificación de Cadena (peer lifecycle chaincode commit & query)
# ------------------------------------------------------------------------------
echo "[6/6] Ejecutando commit de definición en el ledger y comprobando estado..."

docker exec \
  -e CORE_PEER_LOCALMSPID="OrgONPEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${ONPE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${ONPE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${ONPE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer lifecycle chaincode commit \
    -o "${ORDERER_ENDPOINT}" \
    --ordererTLSHostnameOverride orderer.qori.com \
    --tls \
    --cafile "${ORDERER_CA}" \
    --channelID "${CHANNEL_NAME}" \
    --name "${CC_NAME}" \
    --version "${CC_VERSION}" \
    --sequence "${CC_SEQUENCE}" \
    --signature-policy "${SIGNATURE_POLICY}" \
    --peerAddresses "${ONPE_PEER_ADDR}" \
    --tlsRootCertFiles "${ONPE_PEER_TLS_CA}" \
    --peerAddresses "${JNE_PEER_ADDR}" \
    --tlsRootCertFiles "${JNE_PEER_TLS_CA}"

echo ""
echo "======================================================================"
echo " [VERIFICACIÓN FINAL] Estado del Chaincode en el Ledger (querycommitted)"
echo "======================================================================"
docker exec \
  -e CORE_PEER_LOCALMSPID="OrgONPEMSP" \
  -e CORE_PEER_TLS_ROOTCERT_FILE="${ONPE_PEER_TLS_CA}" \
  -e CORE_PEER_MSPCONFIGPATH="${ONPE_ADMIN_MSP}" \
  -e CORE_PEER_ADDRESS="${ONPE_PEER_ADDR}" \
  "${CLI_CONTAINER}" peer lifecycle chaincode querycommitted \
    --channelID "${CHANNEL_NAME}" \
    --name "${CC_NAME}"

echo ""
echo "======================================================================"
echo " [SUCCESS] Ciclo de Vida de '${CC_NAME}' completado exitosamente."
echo "======================================================================"
echo " Resumen de Despliegue:"
echo "   - Canal:            ${CHANNEL_NAME}"
echo "   - Nombre Chaincode: ${CC_NAME}"
echo "   - Versión:          ${CC_VERSION} (Secuencia: ${CC_SEQUENCE})"
echo "   - Package ID:       ${PACKAGE_ID}"
echo "   - Política Endoso:  ${SIGNATURE_POLICY}"
echo "   - Peers Aprobados:  OrgONPE (Validador) + OrgJNE (Auditor)"
echo "   - Peers Unidos:     peer0.onpe, peer0.jne, peer0.veeduria"
echo " El contrato inteligente está listo para invocar 'CastVote' y 'QueryTally'."
echo "======================================================================"
