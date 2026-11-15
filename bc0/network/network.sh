#!/bin/bash
# network.sh
set -e

CHANNEL_NAME="votingchannel"

echo "=========================================================="
echo " PREPARANDO RED FABRIC v2.5 PARA VOTACIÓN ELECTRÓNICA"
echo "=========================================================="

echo "===> Deteniendo contenedores previos y limpiando volúmenes"
docker-compose down -v --remove-orphans
rm -rf crypto-config channel-artifacts
mkdir -p channel-artifacts

echo "===> Generando certificados con cryptogen"
docker run --rm -v "$(pwd):/data" -w /data hyperledger/fabric-tools:2.5 cryptogen generate --config=./crypto-config.yaml

echo "===> Generando bloque génesis del canal '$CHANNEL_NAME'"
docker run --rm -v "$(pwd):/data" -w /data -e FABRIC_CFG_PATH=/data hyperledger/fabric-tools:2.5 configtxgen -profile VotingChannel -outputBlock ./channel-artifacts/${CHANNEL_NAME}.block -channelID $CHANNEL_NAME

echo "===> Generando transacciones de anchor peers"
docker run --rm -v "$(pwd):/data" -w /data -e FABRIC_CFG_PATH=/data hyperledger/fabric-tools:2.5 configtxgen -profile VotingChannel -outputAnchorPeersUpdate ./channel-artifacts/OrgJNEanchors.tx -channelID $CHANNEL_NAME -asOrg OrgJNEMSP
docker run --rm -v "$(pwd):/data" -w /data -e FABRIC_CFG_PATH=/data hyperledger/fabric-tools:2.5 configtxgen -profile VotingChannel -outputAnchorPeersUpdate ./channel-artifacts/OrgONPEanchors.tx -channelID $CHANNEL_NAME -asOrg OrgONPEMSP
docker run --rm -v "$(pwd):/data" -w /data -e FABRIC_CFG_PATH=/data hyperledger/fabric-tools:2.5 configtxgen -profile VotingChannel -outputAnchorPeersUpdate ./channel-artifacts/OrgVeeduriaanchors.tx -channelID $CHANNEL_NAME -asOrg OrgVeeduriaMSP

echo "===> Iniciando la red Fabric (1 Orderer Raft + 3 Peers + 1 CLI)"
docker-compose up -d

echo "===> Esperando 10 segundos para que los nodos inicialicen correctamente..."
sleep 10

echo "===> Uniendo orderer al canal usando osnadmin"
docker exec cli osnadmin channel join --channelID $CHANNEL_NAME --config-block ./channel-artifacts/${CHANNEL_NAME}.block -o orderer.example.com:7053 --ca-file /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/ordererOrganizations/example.com/orderers/orderer.example.com/tls/ca.crt --client-cert /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/ordererOrganizations/example.com/orderers/orderer.example.com/tls/server.crt --client-key /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/ordererOrganizations/example.com/orderers/orderer.example.com/tls/server.key

join_peer() {
  ORG=$1
  PORT=$2
  MSP=$3
  echo "===> Uniendo peer0.$ORG al canal"
  docker exec -e CORE_PEER_LOCALMSPID=$MSP \
    -e CORE_PEER_TLS_ENABLED=true \
    -e CORE_PEER_TLS_ROOTCERT_FILE=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/$ORG.example.com/peers/peer0.$ORG.example.com/tls/ca.crt \
    -e CORE_PEER_MSPCONFIGPATH=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/$ORG.example.com/users/Admin@$ORG.example.com/msp \
    -e CORE_PEER_ADDRESS=peer0.$ORG.example.com:$PORT \
    cli peer channel join -b ./channel-artifacts/${CHANNEL_NAME}.block
}

join_peer "orgjne" "7051" "OrgJNEMSP"
join_peer "orgonpe" "9051" "OrgONPEMSP"
join_peer "orgveeduria" "11051" "OrgVeeduriaMSP"

update_anchor_peers() {
  ORG=$1
  PORT=$2
  MSP=$3
  TX_FILE=$4
  echo "===> Configurando anchor peer para $ORG"
  docker exec -e CORE_PEER_LOCALMSPID=$MSP \
    -e CORE_PEER_TLS_ENABLED=true \
    -e CORE_PEER_TLS_ROOTCERT_FILE=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/$ORG.example.com/peers/peer0.$ORG.example.com/tls/ca.crt \
    -e CORE_PEER_MSPCONFIGPATH=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/$ORG.example.com/users/Admin@$ORG.example.com/msp \
    -e CORE_PEER_ADDRESS=peer0.$ORG.example.com:$PORT \
    cli peer channel update -o orderer.example.com:7050 --ordererTLSHostnameOverride orderer.example.com -c $CHANNEL_NAME -f ./channel-artifacts/$TX_FILE --tls --cafile /opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/ordererOrganizations/example.com/orderers/orderer.example.com/msp/tlscacerts/tlsca.example.com-cert.pem || true
}

echo "===> Esperando a que el channel esté listo para updates (3s)..."
sleep 3

update_anchor_peers "orgjne" "7051" "OrgJNEMSP" "OrgJNEanchors.tx" || true
update_anchor_peers "orgonpe" "9051" "OrgONPEMSP" "OrgONPEanchors.tx" || true
update_anchor_peers "orgveeduria" "11051" "OrgVeeduriaMSP" "OrgVeeduriaanchors.tx" || true

echo "===> Verificando estado de canales unidos en OrgJNE"
docker exec -e CORE_PEER_LOCALMSPID=OrgJNEMSP \
  -e CORE_PEER_TLS_ENABLED=true \
  -e CORE_PEER_TLS_ROOTCERT_FILE=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/orgjne.example.com/peers/peer0.orgjne.example.com/tls/ca.crt \
  -e CORE_PEER_MSPCONFIGPATH=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto-config/peerOrganizations/orgjne.example.com/users/Admin@orgjne.example.com/msp \
  -e CORE_PEER_ADDRESS=peer0.orgjne.example.com:7051 \
  cli peer channel list

echo "=========================================================="
echo " ENTREGABLE 1 COMPLETADO: Red Fabric v2.5 Operativa!"
echo "=========================================================="
