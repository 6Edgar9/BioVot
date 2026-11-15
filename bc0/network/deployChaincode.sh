#!/bin/bash
set -e

CHANNEL_NAME="votingchannel"
CC_NAME="votingcc"
CC_VERSION="1.0"
CC_SEQUENCE=1
CC_POLICY="AND('OrgJNEMSP.peer','OrgONPEMSP.peer')"
CC_SRC_PATH="/opt/gopath/src/github.com/hyperledger/fabric/peer/chaincode"

ORDERER_CA="/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/ordererOrganizations/example.com/orderers/orderer.example.com/msp/tlscacerts/tlsca.example.com-cert.pem"

ORG_JNE_CA="/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/orgjne.example.com/peers/peer0.orgjne.example.com/tls/ca.crt"
ORG_ONPE_CA="/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/orgonpe.example.com/peers/peer0.orgonpe.example.com/tls/ca.crt"
ORG_VEEDURIA_CA="/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/orgveeduria.example.com/peers/peer0.orgveeduria.example.com/tls/ca.crt"

# Funciones auxiliares para establecer el entorno y ejecutar en el cli
function exec_cli_jne() {
    docker exec \
      -e CORE_PEER_LOCALMSPID=OrgJNEMSP \
      -e CORE_PEER_TLS_ENABLED=true \
      -e CORE_PEER_TLS_ROOTCERT_FILE=$ORG_JNE_CA \
      -e CORE_PEER_MSPCONFIGPATH=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/orgjne.example.com/users/Admin@orgjne.example.com/msp \
      -e CORE_PEER_ADDRESS=peer0.orgjne.example.com:7051 \
      cli "$@"
}

function exec_cli_onpe() {
    docker exec \
      -e CORE_PEER_LOCALMSPID=OrgONPEMSP \
      -e CORE_PEER_TLS_ENABLED=true \
      -e CORE_PEER_TLS_ROOTCERT_FILE=$ORG_ONPE_CA \
      -e CORE_PEER_MSPCONFIGPATH=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/orgonpe.example.com/users/Admin@orgonpe.example.com/msp \
      -e CORE_PEER_ADDRESS=peer0.orgonpe.example.com:9051 \
      cli "$@"
}

function exec_cli_veeduria() {
    docker exec \
      -e CORE_PEER_LOCALMSPID=OrgVeeduriaMSP \
      -e CORE_PEER_TLS_ENABLED=true \
      -e CORE_PEER_TLS_ROOTCERT_FILE=$ORG_VEEDURIA_CA \
      -e CORE_PEER_MSPCONFIGPATH=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/orgveeduria.example.com/users/Admin@orgveeduria.example.com/msp \
      -e CORE_PEER_ADDRESS=peer0.orgveeduria.example.com:11051 \
      cli "$@"
}

echo "=========================================================="
echo " EMPAQUETANDO CHAINCODE NODE.JS"
echo "=========================================================="
echo "===> Eliminando node_modules de host para evitar incompatibilidades (Fabric lo instalará internamente)"
rm -rf ../chaincode/node_modules

exec_cli_jne peer lifecycle chaincode package ${CC_NAME}.tar.gz --path ${CC_SRC_PATH} --lang node --label ${CC_NAME}_${CC_VERSION}
echo "===> Chaincode empaquetado exitosamente."

echo "=========================================================="
echo " INSTALANDO EN PEERS"
echo "=========================================================="
echo "===> Instalando en peer0.orgjne..."
exec_cli_jne peer lifecycle chaincode install ${CC_NAME}.tar.gz

echo "===> Instalando en peer0.orgonpe..."
exec_cli_onpe peer lifecycle chaincode install ${CC_NAME}.tar.gz

echo "===> Instalando en peer0.orgveeduria..."
exec_cli_veeduria peer lifecycle chaincode install ${CC_NAME}.tar.gz

echo "=========================================================="
echo " OBTENIENDO PACKAGE_ID"
echo "=========================================================="
PACKAGE_ID=$(exec_cli_jne peer lifecycle chaincode queryinstalled | grep -oP '(?<=Package ID: ).*?(?=,)' || true)

if [ -z "$PACKAGE_ID" ]; then
    PACKAGE_ID=$(exec_cli_jne peer lifecycle chaincode queryinstalled | awk -F "Package ID: " '{print $2}' | awk -F ", Label" '{print $1}')
fi

PACKAGE_ID=$(echo "$PACKAGE_ID" | tr -d '\r' | tr -d '\n')
echo "===> PACKAGE_ID extraído: $PACKAGE_ID"

echo "=========================================================="
echo " APROBANDO DEFINICIÓN (approveformyorg)"
echo "=========================================================="
echo "===> Aprobando OrgJNE..."
exec_cli_jne peer lifecycle chaincode approveformyorg -o orderer.example.com:7050 --ordererTLSHostnameOverride orderer.example.com --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --package-id $PACKAGE_ID --sequence $CC_SEQUENCE --tls --cafile $ORDERER_CA --signature-policy "$CC_POLICY"

echo "===> Aprobando OrgONPE..."
exec_cli_onpe peer lifecycle chaincode approveformyorg -o orderer.example.com:7050 --ordererTLSHostnameOverride orderer.example.com --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --package-id $PACKAGE_ID --sequence $CC_SEQUENCE --tls --cafile $ORDERER_CA --signature-policy "$CC_POLICY"

echo "===> Aprobando OrgVeeduria..."
exec_cli_veeduria peer lifecycle chaincode approveformyorg -o orderer.example.com:7050 --ordererTLSHostnameOverride orderer.example.com --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --package-id $PACKAGE_ID --sequence $CC_SEQUENCE --tls --cafile $ORDERER_CA --signature-policy "$CC_POLICY"

echo "=========================================================="
echo " CHECK COMMIT READINESS"
echo "=========================================================="
exec_cli_jne peer lifecycle chaincode checkcommitreadiness --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --sequence $CC_SEQUENCE --tls --cafile $ORDERER_CA --signature-policy "$CC_POLICY" --output json

echo "=========================================================="
echo " HACIENDO COMMIT EN EL CANAL"
echo "=========================================================="
exec_cli_jne peer lifecycle chaincode commit -o orderer.example.com:7050 --ordererTLSHostnameOverride orderer.example.com --channelID $CHANNEL_NAME --name $CC_NAME --version $CC_VERSION --sequence $CC_SEQUENCE --tls --cafile $ORDERER_CA --peerAddresses peer0.orgjne.example.com:7051 --tlsRootCertFiles $ORG_JNE_CA --peerAddresses peer0.orgonpe.example.com:9051 --tlsRootCertFiles $ORG_ONPE_CA --signature-policy "$CC_POLICY"

echo "=========================================================="
echo " VALIDANDO QUERY COMMITTED"
echo "=========================================================="
exec_cli_jne peer lifecycle chaincode querycommitted --channelID $CHANNEL_NAME --name $CC_NAME

echo "=========================================================="
echo " SMOKE TEST (INVOCACIONES REALES)"
echo "=========================================================="
echo "===> Esperando a que el contenedor del chaincode despierte (10s)..."
sleep 10

echo "===> 1. Registrando votante desde OrgONPE..."
exec_cli_onpe peer chaincode invoke -o orderer.example.com:7050 --ordererTLSHostnameOverride orderer.example.com --tls --cafile $ORDERER_CA -C $CHANNEL_NAME -n $CC_NAME --peerAddresses peer0.orgjne.example.com:7051 --tlsRootCertFiles $ORG_JNE_CA --peerAddresses peer0.orgonpe.example.com:9051 --tlsRootCertFiles $ORG_ONPE_CA -c '{"function":"VoterRegistry:registerVoter","Args":["voter_hash_123", "bio_hash_abc", "proof_xyz"]}'
sleep 3

echo "===> 2. Emitiendo voto anónimo (VoteCast)..."
exec_cli_jne peer chaincode invoke -o orderer.example.com:7050 --ordererTLSHostnameOverride orderer.example.com --tls --cafile $ORDERER_CA -C $CHANNEL_NAME -n $CC_NAME --peerAddresses peer0.orgjne.example.com:7051 --tlsRootCertFiles $ORG_JNE_CA --peerAddresses peer0.orgonpe.example.com:9051 --tlsRootCertFiles $ORG_ONPE_CA -c '{"function":"VoteCast:castVote","Args":["nullifier_001", "encrypted_paillier_vote", "zk_proof_data"]}'
sleep 3

echo "===> 3. Consultando el voto emitido (Auditoría)..."
exec_cli_veeduria peer chaincode query -C $CHANNEL_NAME -n $CC_NAME -c '{"function":"VoteCast:getVote","Args":["nullifier_001"]}'

echo ""
echo "=========================================================="
echo " CHAINCODE DESPLEGADO Y VERIFICADO EXITOSAMENTE"
echo "=========================================================="
