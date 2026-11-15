#!/bin/bash
# ==============================================================================
# SCRIPT DE APAGADO SEGURO DE SERVICIOS - SISTEMA VOTBIO
# ==============================================================================
set -e

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${CYAN}${BOLD}"
echo "================================================================================"
echo "               DETENIENDO INFRAESTRUCTURA Y SERVICIOS DE VOTBIO                 "
echo "================================================================================"
echo -e "${NC}"

# 1. Detener Backend Express Gateway
echo -e "${YELLOW}[1/3] Deteniendo Backend Express Gateway...${NC}"
PID_FILE="$ROOT_DIR/backend/backend.pid"

if [ -f "$PID_FILE" ]; then
    PID=$(cat "$PID_FILE")
    if kill -0 "$PID" 2>/dev/null; then
        echo "Matando proceso backend (PID: $PID)..."
        kill "$PID" 2>/dev/null || true
        sleep 1
    fi
    rm -f "$PID_FILE"
fi

# Asegurar liberación de puerto 3000
if command -v fuser >/dev/null 2>&1; then
    fuser -k 3000/tcp 2>/dev/null || true
elif command -v lsof >/dev/null 2>&1; then
    lsof -ti:3000 | xargs kill -9 2>/dev/null || true
fi
echo -e "${GREEN}✓ Backend Express detenido.${NC}"

# 2. Detener contenedores Docker de Hyperledger Fabric
echo -e "\n${YELLOW}[2/3] Deteniendo contenedores Docker de Fabric v2.5...${NC}"
cd "$ROOT_DIR/network"

if [ "$1" == "--clean" ] || [ "$1" == "--down" ]; then
    echo "Opción detectada: Eliminando contenedores y limpiando volúmenes..."
    docker-compose down -v --remove-orphans 2>/dev/null || docker compose down -v --remove-orphans
    echo -e "${GREEN}✓ Contenedores eliminados y volúmenes limpiados.${NC}"
else
    echo "Deteniendo contenedores de forma segura (preservando estado del ledger en volúmenes)..."
    docker-compose stop 2>/dev/null || docker compose stop
    echo -e "${GREEN}✓ Contenedores de Fabric detenidos sin alterar el ledger.${NC}"
fi

# 3. Finalización
echo -e "\n${YELLOW}[3/3] Verificando estado final...${NC}"
echo -e "${GREEN}${BOLD}"
echo "================================================================================"
echo "          ✓ Todos los servicios de VotBio han sido detenidos con éxito.         "
echo "================================================================================"
echo -e "${NC}"
echo -e "Para volver a iniciar todo el sistema y validarlo automáticamente, ejecute:"
echo -e "  ${CYAN}./start-and-validate.sh${NC}\n"
