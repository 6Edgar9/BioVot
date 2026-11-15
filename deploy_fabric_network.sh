#!/usr/bin/env bash

# ==============================================================================
# QORI ELECTORAL SYSTEM - HYPERLEDGER FABRIC v2.5 DEPLOYMENT SCRIPT
# Architecture: Real Blockchain Network (Abandoning Simulation/Mock)
# Organizations:
#   - OrgONPE     (Principal Validator - MSP: OrgONPEMSP)
#   - OrgJNE      (Electoral Auditor   - MSP: OrgJNEMSP)
#   - OrgVeeduria (Civil Observer      - MSP: OrgVeeduriaMSP)
# Consensus: Raft (orderer.qori.com)
# Endorsement Policy: Majority endorsement of ONPE and JNE
# State Database: CouchDB
# ==============================================================================

set -euo pipefail

NETWORK_DIR="QoriNetwork"
CHANNEL_NAME="qorichannel"
CHANNEL_PROFILE="QoriChannel"
ORDERER_GENESIS_PROFILE="QoriOrdererGenesis"

echo "======================================================================"
echo " [QORI FABRIC v2.5] Despliegue de Red Blockchain Real de Votación"
echo "======================================================================"

# ------------------------------------------------------------------------------
# 1. Comprobación de Prerrequisitos (Docker, Compose y Binarios Fabric)
# ------------------------------------------------------------------------------
echo "[1/6] Verificando herramientas y binarios de Hyperledger Fabric v2.5..."

# Detección de comando Docker Compose (V2 plugin o standalone)
if docker compose version >/dev/null 2>&1; then
    COMPOSE_CMD="docker compose"
elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE_CMD="docker-compose"
else
    echo " [ERROR] Ni 'docker compose' ni 'docker-compose' están instalados o disponibles en el PATH."
    exit 1
fi

# Detección de binarios cryptogen y configtxgen
if ! command -v cryptogen >/dev/null 2>&1 || ! command -v configtxgen >/dev/null 2>&1; then
    # Búsqueda preventiva en ./bin o ../bin por si se descargaron localmente
    if [ -f "./bin/cryptogen" ] && [ -f "./bin/configtxgen" ]; then
        echo " -> Binarios encontrados en ./bin. Añadiendo al PATH local."
        export PATH="$PWD/bin:$PATH"
    elif [ -f "../bin/cryptogen" ] && [ -f "../bin/configtxgen" ]; then
        echo " -> Binarios encontrados en ../bin. Añadiendo al PATH local."
        export PATH="$(cd .. && pwd)/bin:$PATH"
    else
        echo ""
        echo "======================================================================"
        echo " [ERROR CRÍTICO] Los binarios oficiales de Fabric no fueron encontrados en el PATH:"
        echo "   - cryptogen (requerido para generación criptográfica X.509)"
        echo "   - configtxgen (requerido para transacciones y génesis del canal)"
        echo "======================================================================"
        echo " Para descargar e instalar los binarios oficiales de Hyperledger Fabric v2.5:"
        echo ""
        echo "   curl -sSLO https://raw.githubusercontent.com/hyperledger/fabric/main/scripts/install-fabric.sh"
        echo "   chmod +x install-fabric.sh"
        echo "   ./install-fabric.sh --fabric-version 2.5.9 --ca-version 1.5.12 binary docker"
        echo "   export PATH=\$PWD/bin:\$PATH"
        echo ""
        echo " Una vez agregados los binarios a su PATH, vuelva a ejecutar:"
        echo "   ./deploy_fabric_network.sh"
        echo "======================================================================"
        exit 1
    fi
fi

echo " -> Docker Compose: OK (${COMPOSE_CMD})"
echo " -> cryptogen:      OK ($(which cryptogen))"
echo " -> configtxgen:    OK ($(which configtxgen))"

# ------------------------------------------------------------------------------
# 2. Creación de Estructura de Directorios
# ------------------------------------------------------------------------------
echo "[2/6] Inicializando árbol de directorios en ./${NETWORK_DIR}..."

mkdir -p "${NETWORK_DIR}/crypto-config"
mkdir -p "${NETWORK_DIR}/channel-artifacts"

# ------------------------------------------------------------------------------
# 3. Generación de Archivos de Configuración de Fabric
# ------------------------------------------------------------------------------
echo "[3/6] Generando especificaciones de arquitectura (crypto-config, configtx, docker-compose)..."

# 3.1 Generación de crypto-config.yaml
cat << 'EOF' > "${NETWORK_DIR}/crypto-config.yaml"
# ------------------------------------------------------------------------------
# Criptografía X.509 para la Red Electoral Qori (Hyperledger Fabric v2.5)
# ------------------------------------------------------------------------------
OrdererOrgs:
  - Name: Orderer
    Domain: qori.com
    EnableNodeOUs: true
    Specs:
      - Hostname: orderer
        CommonName: orderer.qori.com

PeerOrgs:
  # Organización Electoral 1: ONPE (Validador Principal)
  - Name: OrgONPE
    Domain: onpe.qori.com
    EnableNodeOUs: true
    Template:
      Count: 1
    Users:
      Count: 1

  # Organización Electoral 2: JNE (Auditor de Legalidad y Resoluciones)
  - Name: OrgJNE
    Domain: jne.qori.com
    EnableNodeOUs: true
    Template:
      Count: 1
    Users:
      Count: 1

  # Organización Electoral 3: Veeduría Ciudadana (Observador Internacional/Civil)
  - Name: OrgVeeduria
    Domain: veeduria.qori.com
    EnableNodeOUs: true
    Template:
      Count: 1
    Users:
      Count: 1
EOF
echo " -> ${NETWORK_DIR}/crypto-config.yaml generado."

# 3.2 Generación de configtx.yaml
cat << 'EOF' > "${NETWORK_DIR}/configtx.yaml"
# ------------------------------------------------------------------------------
# Especificación de Consorcio, Canal y Políticas de Endoso para Qori
# ------------------------------------------------------------------------------
---
Organizations:
  - &OrdererOrg
    Name: OrdererOrg
    ID: OrdererMSP
    MSPDir: crypto-config/ordererOrganizations/qori.com/msp
    Policies:
      Readers:
        Type: Signature
        Rule: "OR('OrdererMSP.member')"
      Writers:
        Type: Signature
        Rule: "OR('OrdererMSP.member')"
      Admins:
        Type: Signature
        Rule: "OR('OrdererMSP.admin')"
    OrdererEndpoints:
      - orderer.qori.com:7050

  - &OrgONPE
    Name: OrgONPEMSP
    ID: OrgONPEMSP
    MSPDir: crypto-config/peerOrganizations/onpe.qori.com/msp
    Policies:
      Readers:
        Type: Signature
        Rule: "OR('OrgONPEMSP.admin', 'OrgONPEMSP.peer', 'OrgONPEMSP.client')"
      Writers:
        Type: Signature
        Rule: "OR('OrgONPEMSP.admin', 'OrgONPEMSP.client')"
      Admins:
        Type: Signature
        Rule: "OR('OrgONPEMSP.admin')"
      Endorsement:
        Type: Signature
        Rule: "OR('OrgONPEMSP.peer')"
    AnchorPeers:
      - Host: peer0.onpe.qori.com
        Port: 7051

  - &OrgJNE
    Name: OrgJNEMSP
    ID: OrgJNEMSP
    MSPDir: crypto-config/peerOrganizations/jne.qori.com/msp
    Policies:
      Readers:
        Type: Signature
        Rule: "OR('OrgJNEMSP.admin', 'OrgJNEMSP.peer', 'OrgJNEMSP.client')"
      Writers:
        Type: Signature
        Rule: "OR('OrgJNEMSP.admin', 'OrgJNEMSP.client')"
      Admins:
        Type: Signature
        Rule: "OR('OrgJNEMSP.admin')"
      Endorsement:
        Type: Signature
        Rule: "OR('OrgJNEMSP.peer')"
    AnchorPeers:
      - Host: peer0.jne.qori.com
        Port: 8051

  - &OrgVeeduria
    Name: OrgVeeduriaMSP
    ID: OrgVeeduriaMSP
    MSPDir: crypto-config/peerOrganizations/veeduria.qori.com/msp
    Policies:
      Readers:
        Type: Signature
        Rule: "OR('OrgVeeduriaMSP.admin', 'OrgVeeduriaMSP.peer', 'OrgVeeduriaMSP.client')"
      Writers:
        Type: Signature
        Rule: "OR('OrgVeeduriaMSP.admin', 'OrgVeeduriaMSP.client')"
      Admins:
        Type: Signature
        Rule: "OR('OrgVeeduriaMSP.admin')"
      Endorsement:
        Type: Signature
        Rule: "OR('OrgVeeduriaMSP.peer')"
    AnchorPeers:
      - Host: peer0.veeduria.qori.com
        Port: 9051

Capabilities:
  Channel: &ChannelCapabilities
    V2_0: true
  Orderer: &OrdererCapabilities
    V2_0: true
  Application: &ApplicationCapabilities
    V2_5: true

Application: &ApplicationDefaults
  Organizations:
  Policies:
    LifecycleEndorsement:
      Type: ImplicitMeta
      Rule: "MAJORITY Endorsement"
    # Política de Endoso Estricta: Mayoría de firmas entre ONPE (validador) y JNE (auditor)
    Endorsement:
      Type: Signature
      Rule: "AND('OrgONPEMSP.peer', 'OrgJNEMSP.peer')"
    Readers:
      Type: ImplicitMeta
      Rule: "ANY Readers"
    Writers:
      Type: ImplicitMeta
      Rule: "ANY Writers"
    Admins:
      Type: ImplicitMeta
      Rule: "MAJORITY Admins"
  Capabilities:
    <<: *ApplicationCapabilities

Orderer: &OrdererDefaults
  OrdererType: etcdraft
  Addresses:
    - orderer.qori.com:7050
  BatchTimeout: 2s
  BatchSize:
    MaxMessageCount: 100
    AbsoluteMaxBytes: 99 MB
    PreferredMaxBytes: 2048 KB
  EtcdRaft:
    Consenters:
      - Host: orderer.qori.com
        Port: 7050
        ClientTLSCert: crypto-config/ordererOrganizations/qori.com/orderers/orderer.qori.com/tls/server.crt
        ServerTLSCert: crypto-config/ordererOrganizations/qori.com/orderers/orderer.qori.com/tls/server.crt
  Organizations:
  Policies:
    Readers:
      Type: ImplicitMeta
      Rule: "ANY Readers"
    Writers:
      Type: ImplicitMeta
      Rule: "ANY Writers"
    Admins:
      Type: ImplicitMeta
      Rule: "MAJORITY Admins"
    BlockValidation:
      Type: ImplicitMeta
      Rule: "ANY Writers"

Channel: &ChannelDefaults
  Policies:
    Readers:
      Type: ImplicitMeta
      Rule: "ANY Readers"
    Writers:
      Type: ImplicitMeta
      Rule: "ANY Writers"
    Admins:
      Type: ImplicitMeta
      Rule: "MAJORITY Admins"
  Capabilities:
    <<: *ChannelCapabilities

Profiles:
  # Perfil Génesis para el Orderer Raft
  QoriOrdererGenesis:
    <<: *ChannelDefaults
    Orderer:
      <<: *OrdererDefaults
      Organizations:
        - *OrdererOrg
      Capabilities: *OrdererCapabilities
    Consortiums:
      QoriConsortium:
        Organizations:
          - *OrgONPE
          - *OrgJNE
          - *OrgVeeduria

  # Perfil del Canal Electoral QoriChannel
  QoriChannel:
    Consortium: QoriConsortium
    <<: *ChannelDefaults
    Orderer:
      <<: *OrdererDefaults
      Organizations:
        - *OrdererOrg
      Capabilities: *OrdererCapabilities
    Application:
      <<: *ApplicationDefaults
      Organizations:
        - *OrgONPE
        - *OrgJNE
        - *OrgVeeduria
      Capabilities: *ApplicationCapabilities
      Policies:
        LifecycleEndorsement:
          Type: ImplicitMeta
          Rule: "MAJORITY Endorsement"
        Endorsement:
          Type: Signature
          Rule: "AND('OrgONPEMSP.peer', 'OrgJNEMSP.peer')"
        Readers:
          Type: ImplicitMeta
          Rule: "ANY Readers"
        Writers:
          Type: ImplicitMeta
          Rule: "ANY Writers"
        Admins:
          Type: ImplicitMeta
          Rule: "MAJORITY Admins"
EOF
echo " -> ${NETWORK_DIR}/configtx.yaml generado."

# 3.3 Generación de docker-compose-fabric.yml
cat << 'EOF' > "${NETWORK_DIR}/docker-compose-fabric.yml"
# ------------------------------------------------------------------------------
# Despliegue de Nodos Fabric v2.5 y State Databases CouchDB
# Conectado a la red existente: qori-network
# ------------------------------------------------------------------------------
services:
  # ----------------------------------------------------------------------------
  # Servicio de Ordenamiento Raft (orderer.qori.com)
  # ----------------------------------------------------------------------------
  orderer.qori.com:
    container_name: orderer.qori.com
    image: hyperledger/fabric-orderer:2.5
    environment:
      - FABRIC_LOGGING_SPEC=INFO
      - ORDERER_GENERAL_LISTENADDRESS=0.0.0.0
      - ORDERER_GENERAL_LISTENPORT=7050
      - ORDERER_GENERAL_LOCALMSPID=OrdererMSP
      - ORDERER_GENERAL_LOCALMSPDIR=/var/hyperledger/orderer/msp
      - ORDERER_GENERAL_BOOTSTRAPMETHOD=file
      - ORDERER_GENERAL_BOOTSTRAPFILE=/var/hyperledger/orderer/orderer.genesis.block
      - ORDERER_GENERAL_TLS_ENABLED=true
      - ORDERER_GENERAL_TLS_PRIVATEKEY=/var/hyperledger/orderer/tls/server.key
      - ORDERER_GENERAL_TLS_CERTIFICATE=/var/hyperledger/orderer/tls/server.crt
      - ORDERER_GENERAL_TLS_ROOTCAS=[/var/hyperledger/orderer/tls/ca.crt]
      - ORDERER_GENERAL_CLUSTER_CLIENTCERTIFICATE=/var/hyperledger/orderer/tls/server.crt
      - ORDERER_GENERAL_CLUSTER_CLIENTPRIVATEKEY=/var/hyperledger/orderer/tls/server.key
      - ORDERER_GENERAL_CLUSTER_ROOTCAS=[/var/hyperledger/orderer/tls/ca.crt]
      - ORDERER_OPERATIONS_LISTENADDRESS=0.0.0.0:9443
      - ORDERER_ADMIN_LISTENADDRESS=0.0.0.0:7053
      - ORDERER_ADMIN_TLS_ENABLED=true
      - ORDERER_ADMIN_TLS_PRIVATEKEY=/var/hyperledger/orderer/tls/server.key
      - ORDERER_ADMIN_TLS_CERTIFICATE=/var/hyperledger/orderer/tls/server.crt
      - ORDERER_ADMIN_TLS_ROOTCAS=[/var/hyperledger/orderer/tls/ca.crt]
      - ORDERER_ADMIN_TLS_CLIENTROOTCAS=[/var/hyperledger/orderer/tls/ca.crt]
      - ORDERER_CHANNELPARTICIPATION_ENABLED=true
    working_dir: /opt/gopath/src/github.com/hyperledger/fabric
    command: orderer
    volumes:
      - ./channel-artifacts/genesis.block:/var/hyperledger/orderer/orderer.genesis.block
      - ./crypto-config/ordererOrganizations/qori.com/orderers/orderer.qori.com/msp:/var/hyperledger/orderer/msp
      - ./crypto-config/ordererOrganizations/qori.com/orderers/orderer.qori.com/tls/:/var/hyperledger/orderer/tls
      - orderer.qori.com:/var/hyperledger/production/orderer
    ports:
      - "7050:7050"
      - "7053:7053"
    networks:
      - qori-network

  # ----------------------------------------------------------------------------
  # OrgONPE (Validador Principal): CouchDB + Peer0
  # ----------------------------------------------------------------------------
  couchdb_onpe:
    container_name: couchdb_onpe
    image: couchdb:3.3.3
    environment:
      - COUCHDB_USER=admin
      - COUCHDB_PASSWORD=adminpw
    ports:
      - "5984:5984"
    volumes:
      - couchdb_onpe:/opt/couchdb/data
    networks:
      - qori-network

  peer0.onpe.qori.com:
    container_name: peer0.onpe.qori.com
    image: hyperledger/fabric-peer:2.5
    environment:
      - FABRIC_CFG_PATH=/etc/hyperledger/fabric
      - FABRIC_LOGGING_SPEC=INFO
      - CORE_PEER_TLS_ENABLED=true
      - CORE_PEER_PROFILE_ENABLED=false
      - CORE_PEER_TLS_CERT_FILE=/etc/hyperledger/fabric/tls/server.crt
      - CORE_PEER_TLS_KEY_FILE=/etc/hyperledger/fabric/tls/server.key
      - CORE_PEER_TLS_ROOTCERT_FILE=/etc/hyperledger/fabric/tls/ca.crt
      - CORE_PEER_ID=peer0.onpe.qori.com
      - CORE_PEER_ADDRESS=peer0.onpe.qori.com:7051
      - CORE_PEER_LISTENADDRESS=0.0.0.0:7051
      - CORE_PEER_CHAINCODEADDRESS=peer0.onpe.qori.com:7052
      - CORE_PEER_CHAINCODELISTENADDRESS=0.0.0.0:7052
      - CORE_PEER_GOSSIP_BOOTSTRAP=peer0.onpe.qori.com:7051
      - CORE_PEER_GOSSIP_EXTERNALENDPOINT=peer0.onpe.qori.com:7051
      - CORE_PEER_LOCALMSPID=OrgONPEMSP
      - CORE_PEER_MSPCONFIGPATH=/etc/hyperledger/fabric/msp
      - CORE_VM_ENDPOINT=unix:///host/var/run/docker.sock
      - CORE_VM_DOCKER_HOSTCONFIG_NETWORKMODE=qori-network
      - CORE_CHAINCODE_EXECUTETIMEOUT=300s
      - CORE_LEDGER_STATE_STATEDATABASE=CouchDB
      - CORE_LEDGER_STATE_COUCHDBCONFIG_COUCHDBADDRESS=couchdb_onpe:5984
      - CORE_LEDGER_STATE_COUCHDBCONFIG_USERNAME=admin
      - CORE_LEDGER_STATE_COUCHDBCONFIG_PASSWORD=adminpw
    working_dir: /opt/gopath/src/github.com/hyperledger/fabric/peer
    command: peer node start
    volumes:
      - /var/run/docker.sock:/host/var/run/docker.sock
      - ./crypto-config/peerOrganizations/onpe.qori.com/peers/peer0.onpe.qori.com/msp:/etc/hyperledger/fabric/msp
      - ./crypto-config/peerOrganizations/onpe.qori.com/peers/peer0.onpe.qori.com/tls:/etc/hyperledger/fabric/tls
      - peer0.onpe.qori.com:/var/hyperledger/production
    ports:
      - "7051:7051"
      - "7052:7052"
    depends_on:
      - couchdb_onpe
    networks:
      - qori-network

  # ----------------------------------------------------------------------------
  # OrgJNE (Auditor de Legalidad): CouchDB + Peer0
  # ----------------------------------------------------------------------------
  couchdb_jne:
    container_name: couchdb_jne
    image: couchdb:3.3.3
    environment:
      - COUCHDB_USER=admin
      - COUCHDB_PASSWORD=adminpw
    ports:
      - "7984:5984"
    volumes:
      - couchdb_jne:/opt/couchdb/data
    networks:
      - qori-network

  peer0.jne.qori.com:
    container_name: peer0.jne.qori.com
    image: hyperledger/fabric-peer:2.5
    environment:
      - FABRIC_CFG_PATH=/etc/hyperledger/fabric
      - FABRIC_LOGGING_SPEC=INFO
      - CORE_PEER_TLS_ENABLED=true
      - CORE_PEER_PROFILE_ENABLED=false
      - CORE_PEER_TLS_CERT_FILE=/etc/hyperledger/fabric/tls/server.crt
      - CORE_PEER_TLS_KEY_FILE=/etc/hyperledger/fabric/tls/server.key
      - CORE_PEER_TLS_ROOTCERT_FILE=/etc/hyperledger/fabric/tls/ca.crt
      - CORE_PEER_ID=peer0.jne.qori.com
      - CORE_PEER_ADDRESS=peer0.jne.qori.com:8051
      - CORE_PEER_LISTENADDRESS=0.0.0.0:8051
      - CORE_PEER_CHAINCODEADDRESS=peer0.jne.qori.com:8052
      - CORE_PEER_CHAINCODELISTENADDRESS=0.0.0.0:8052
      - CORE_PEER_GOSSIP_BOOTSTRAP=peer0.jne.qori.com:8051
      - CORE_PEER_GOSSIP_EXTERNALENDPOINT=peer0.jne.qori.com:8051
      - CORE_PEER_LOCALMSPID=OrgJNEMSP
      - CORE_PEER_MSPCONFIGPATH=/etc/hyperledger/fabric/msp
      - CORE_VM_ENDPOINT=unix:///host/var/run/docker.sock
      - CORE_VM_DOCKER_HOSTCONFIG_NETWORKMODE=qori-network
      - CORE_CHAINCODE_EXECUTETIMEOUT=300s
      - CORE_LEDGER_STATE_STATEDATABASE=CouchDB
      - CORE_LEDGER_STATE_COUCHDBCONFIG_COUCHDBADDRESS=couchdb_jne:5984
      - CORE_LEDGER_STATE_COUCHDBCONFIG_USERNAME=admin
      - CORE_LEDGER_STATE_COUCHDBCONFIG_PASSWORD=adminpw
    working_dir: /opt/gopath/src/github.com/hyperledger/fabric/peer
    command: peer node start
    volumes:
      - /var/run/docker.sock:/host/var/run/docker.sock
      - ./crypto-config/peerOrganizations/jne.qori.com/peers/peer0.jne.qori.com/msp:/etc/hyperledger/fabric/msp
      - ./crypto-config/peerOrganizations/jne.qori.com/peers/peer0.jne.qori.com/tls:/etc/hyperledger/fabric/tls
      - peer0.jne.qori.com:/var/hyperledger/production
    ports:
      - "8051:8051"
      - "8052:8052"
    depends_on:
      - couchdb_jne
    networks:
      - qori-network

  # ----------------------------------------------------------------------------
  # OrgVeeduria (Observador Ciudadano): CouchDB + Peer0
  # ----------------------------------------------------------------------------
  couchdb_veeduria:
    container_name: couchdb_veeduria
    image: couchdb:3.3.3
    environment:
      - COUCHDB_USER=admin
      - COUCHDB_PASSWORD=adminpw
    ports:
      - "9984:5984"
    volumes:
      - couchdb_veeduria:/opt/couchdb/data
    networks:
      - qori-network

  peer0.veeduria.qori.com:
    container_name: peer0.veeduria.qori.com
    image: hyperledger/fabric-peer:2.5
    environment:
      - FABRIC_CFG_PATH=/etc/hyperledger/fabric
      - FABRIC_LOGGING_SPEC=INFO
      - CORE_PEER_TLS_ENABLED=true
      - CORE_PEER_PROFILE_ENABLED=false
      - CORE_PEER_TLS_CERT_FILE=/etc/hyperledger/fabric/tls/server.crt
      - CORE_PEER_TLS_KEY_FILE=/etc/hyperledger/fabric/tls/server.key
      - CORE_PEER_TLS_ROOTCERT_FILE=/etc/hyperledger/fabric/tls/ca.crt
      - CORE_PEER_ID=peer0.veeduria.qori.com
      - CORE_PEER_ADDRESS=peer0.veeduria.qori.com:9051
      - CORE_PEER_LISTENADDRESS=0.0.0.0:9051
      - CORE_PEER_CHAINCODEADDRESS=peer0.veeduria.qori.com:9052
      - CORE_PEER_CHAINCODELISTENADDRESS=0.0.0.0:9052
      - CORE_PEER_GOSSIP_BOOTSTRAP=peer0.veeduria.qori.com:9051
      - CORE_PEER_GOSSIP_EXTERNALENDPOINT=peer0.veeduria.qori.com:9051
      - CORE_PEER_LOCALMSPID=OrgVeeduriaMSP
      - CORE_PEER_MSPCONFIGPATH=/etc/hyperledger/fabric/msp
      - CORE_VM_ENDPOINT=unix:///host/var/run/docker.sock
      - CORE_VM_DOCKER_HOSTCONFIG_NETWORKMODE=qori-network
      - CORE_CHAINCODE_EXECUTETIMEOUT=300s
      - CORE_LEDGER_STATE_STATEDATABASE=CouchDB
      - CORE_LEDGER_STATE_COUCHDBCONFIG_COUCHDBADDRESS=couchdb_veeduria:5984
      - CORE_LEDGER_STATE_COUCHDBCONFIG_USERNAME=admin
      - CORE_LEDGER_STATE_COUCHDBCONFIG_PASSWORD=adminpw
    working_dir: /opt/gopath/src/github.com/hyperledger/fabric/peer
    command: peer node start
    volumes:
      - /var/run/docker.sock:/host/var/run/docker.sock
      - ./crypto-config/peerOrganizations/veeduria.qori.com/peers/peer0.veeduria.qori.com/msp:/etc/hyperledger/fabric/msp
      - ./crypto-config/peerOrganizations/veeduria.qori.com/peers/peer0.veeduria.qori.com/tls:/etc/hyperledger/fabric/tls
      - peer0.veeduria.qori.com:/var/hyperledger/production
    ports:
      - "9051:9051"
      - "9052:9052"
    depends_on:
      - couchdb_veeduria
    networks:
      - qori-network

  # ----------------------------------------------------------------------------
  # Fabric Tools CLI: Para administración del canal e instalación del Chaincode
  # ----------------------------------------------------------------------------
  cli:
    container_name: cli.qori.com
    image: hyperledger/fabric-tools:2.5
    tty: true
    stdin_open: true
    environment:
      - GOPATH=/opt/gopath
      - CORE_VM_ENDPOINT=unix:///host/var/run/docker.sock
      - FABRIC_LOGGING_SPEC=INFO
      - CORE_PEER_ID=cli.qori.com
      - CORE_PEER_ADDRESS=peer0.onpe.qori.com:7051
      - CORE_PEER_LOCALMSPID=OrgONPEMSP
      - CORE_PEER_TLS_ENABLED=true
      - CORE_PEER_TLS_CERT_FILE=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/onpe.qori.com/peers/peer0.onpe.qori.com/tls/server.crt
      - CORE_PEER_TLS_KEY_FILE=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/onpe.qori.com/peers/peer0.onpe.qori.com/tls/server.key
      - CORE_PEER_TLS_ROOTCERT_FILE=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/onpe.qori.com/peers/peer0.onpe.qori.com/tls/ca.crt
      - CORE_PEER_MSPCONFIGPATH=/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto/peerOrganizations/onpe.qori.com/users/Admin@onpe.qori.com/msp
    working_dir: /opt/gopath/src/github.com/hyperledger/fabric/peer
    command: /bin/bash
    volumes:
      - /var/run/docker.sock:/host/var/run/docker.sock
      - ./crypto-config:/opt/gopath/src/github.com/hyperledger/fabric/peer/crypto
      - ./channel-artifacts:/opt/gopath/src/github.com/hyperledger/fabric/peer/channel-artifacts
      - ../QoriChainCode:/opt/gopath/src/github.com/hyperledger/fabric/peer/chaincode/QoriChainCode
    networks:
      - qori-network
    depends_on:
      - orderer.qori.com
      - peer0.onpe.qori.com
      - peer0.jne.qori.com
      - peer0.veeduria.qori.com

volumes:
  orderer.qori.com:
  peer0.onpe.qori.com:
  peer0.jne.qori.com:
  peer0.veeduria.qori.com:
  couchdb_onpe:
  couchdb_jne:
  couchdb_veeduria:

networks:
  qori-network:
    name: qori-network
    external: true
EOF
echo " -> ${NETWORK_DIR}/docker-compose-fabric.yml generado."

# ------------------------------------------------------------------------------
# 4. Generación Criptográfica con cryptogen
# ------------------------------------------------------------------------------
echo "[4/6] Generando certificados X.509 e identidades MSP con cryptogen..."
cd "${NETWORK_DIR}"

if [ -d "crypto-config/peerOrganizations" ] || [ -d "crypto-config/ordererOrganizations" ]; then
    echo " -> Certificados previos detectados en crypto-config/. Recreando..."
    rm -rf crypto-config/*
fi

cryptogen generate --config=./crypto-config.yaml --output="crypto-config"
echo " -> Certificados de ONPE, JNE, Veeduría y Orderer generados con éxito."

# ------------------------------------------------------------------------------
# 5. Generación de Artefactos de Canal con configtxgen
# ------------------------------------------------------------------------------
echo "[5/6] Generando bloque génesis y transacciones del canal con configtxgen..."

export FABRIC_CFG_PATH="$PWD"

# 5.1 Bloque Génesis para el Orderer Raft
configtxgen -profile "${ORDERER_GENESIS_PROFILE}" \
  -channelID "sys-channel" \
  -outputBlock "./channel-artifacts/genesis.block"
echo " -> Bloque génesis de ordenamiento creado: ./channel-artifacts/genesis.block"

# 5.2 Bloque Génesis del Canal Electoral (Canal Autónomo en Fabric v2.5)
configtxgen -profile "${CHANNEL_PROFILE}" \
  -channelID "${CHANNEL_NAME}" \
  -outputBlock "./channel-artifacts/${CHANNEL_NAME}.block"
echo " -> Bloque génesis del canal de aplicación creado: ./channel-artifacts/${CHANNEL_NAME}.block"

# 5.3 Transacción de Creación de Canal (compatibilidad estándar)
configtxgen -profile "${CHANNEL_PROFILE}" \
  -channelID "${CHANNEL_NAME}" \
  -outputCreateChannelTx "./channel-artifacts/${CHANNEL_NAME}.tx"
echo " -> Transacción de creación de canal creada: ./channel-artifacts/${CHANNEL_NAME}.tx"

# 5.4 Transacciones de Anchor Peers para descubrimiento de Gossip
configtxgen -profile "${CHANNEL_PROFILE}" \
  -channelID "${CHANNEL_NAME}" \
  -outputAnchorPeersUpdate "./channel-artifacts/OrgONPEMSPanchors.tx" \
  -asOrg OrgONPEMSP
echo " -> Anchor peer update para OrgONPE generado."

configtxgen -profile "${CHANNEL_PROFILE}" \
  -channelID "${CHANNEL_NAME}" \
  -outputAnchorPeersUpdate "./channel-artifacts/OrgJNEMSPanchors.tx" \
  -asOrg OrgJNEMSP
echo " -> Anchor peer update para OrgJNE generado."

configtxgen -profile "${CHANNEL_PROFILE}" \
  -channelID "${CHANNEL_NAME}" \
  -outputAnchorPeersUpdate "./channel-artifacts/OrgVeeduriaMSPanchors.tx" \
  -asOrg OrgVeeduriaMSP
echo " -> Anchor peer update para OrgVeeduria generado."

# ------------------------------------------------------------------------------
# 6. Verificación de Red Docker y Levantamiento de Contenedores
# ------------------------------------------------------------------------------
echo "[6/6] Verificando red compartida y levantando contenedores de Fabric..."

if ! docker network inspect qori-network >/dev/null 2>&1; then
    echo " -> Creando red Docker qori-network..."
    docker network create qori-network
else
    echo " -> Red Docker qori-network ya existe y está activa."
fi

# Despliegue de los contenedores
${COMPOSE_CMD} -f docker-compose-fabric.yml up -d

echo ""
echo "======================================================================"
echo " [ESTADO DE LA RED FABRIC v2.5]"
echo "======================================================================"
${COMPOSE_CMD} -f docker-compose-fabric.yml ps

echo ""
echo "======================================================================"
echo " [SUCCESS] Red Hyperledger Fabric v2.5 'Qori' desplegada exitosamente."
echo "======================================================================"
echo " Organizaciones y Componentes Operativos:"
echo "   - Orderer Raft:        orderer.qori.com:7050"
echo "   - OrgONPE (Validador): peer0.onpe.qori.com:7051     | CouchDB: 5984"
echo "   - OrgJNE (Auditor):    peer0.jne.qori.com:8051      | CouchDB: 7984"
echo "   - OrgVeeduria (Observ):peer0.veeduria.qori.com:9051 | CouchDB: 9984"
echo "   - Consola CLI:         cli.qori.com"
echo " Políticas de Endoso Activas:"
echo "   - Endorsement: AND('OrgONPEMSP.peer', 'OrgJNEMSP.peer')"
echo " Artefactos Generados en: ${NETWORK_DIR}/channel-artifacts/"
echo " La red está lista para crear el canal e instalar el QoriChainCode."
echo "======================================================================"
