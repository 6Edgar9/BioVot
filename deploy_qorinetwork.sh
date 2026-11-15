#!/usr/bin/env bash

# ==============================================================================
# Qori Voting System - Unified Microservices Deployment Script
# Architecture: Zero-Trust Private Network with Gateway Ingress
# Author: Principal DevOps Architect
# ==============================================================================

set -euo pipefail

echo "======================================================================"
echo " [QORI BLOCKCHAIN] Iniciando orquestación de red y microservicios..."
echo "======================================================================"

# ------------------------------------------------------------------------------
# 1. Limpieza de contenedores previos / huérfanos para evitar conflictos de puertos
# ------------------------------------------------------------------------------
echo "[1/4] Destruyendo contenedores previos y limpiando recursos huérfanos..."
CONTAINERS=("qorigateway" "qorivision" "qoricore" "qorikey")

for container in "${CONTAINERS[@]}"; do
    if docker ps -a --format '{{.Names}}' | grep -Eq "^${container}\$"; then
        echo " -> Eliminando contenedor previo: ${container}"
        docker rm -f "${container}" > /dev/null 2>&1 || true
    fi
done

# Opcional: remover contenedores huérfanos si existía un compose previo
if [ -f "docker-compose.yml" ]; then
    docker compose down --remove-orphans > /dev/null 2>&1 || true
fi

# ------------------------------------------------------------------------------
# 2. Generación del archivo maestro docker-compose.yml
# ------------------------------------------------------------------------------
echo "[2/4] Generando especificación de infraestructura docker-compose.yml..."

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
    driver: bridge
    name: qori-network
EOF

echo " -> docker-compose.yml creado exitosamente."

# ------------------------------------------------------------------------------
# 3. Despliegue de la orquestación completa
# ------------------------------------------------------------------------------
echo "[3/4] Desplegando stack con Docker Compose en modo desacoplado..."
docker compose up -d

# ------------------------------------------------------------------------------
# 4. Verificación de estado y mensaje de éxito
# ------------------------------------------------------------------------------
echo "[4/4] Verificando estado del despliegue..."
docker compose ps

echo ""
echo "======================================================================"
echo " [SUCCESS] Infraestructura de microservicios unificada y blindada tras el API Gateway."
echo " - Red Privada: qori-network (Modo Bridge aislado)"
echo " - Servicios internos (Zero-Trust, sin puertos expuestos al host):"
echo "     * qoricore:  http://qoricore:8080"
echo "     * qorivision: http://qorivision:8081"
echo "     * qorikey:    http://qorikey:8082"
echo " - Punto de Entrada Público (Ingress):"
echo "     * qorigateway: http://localhost:3000"
echo "======================================================================"
