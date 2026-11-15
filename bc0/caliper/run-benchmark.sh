#!/bin/bash
# ==============================================================================
# Script de Ejecución Automatizada de Hyperledger Caliper v0.6 para Fabric v2.5
# ==============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=================================================================="
echo ">>> INICIANDO BENCHMARK DE RENDIMIENTO (HYPERLEDGER CALIPER) <<<"
echo "=================================================================="

# 1. Verificar estado del contenedor cli y peer de OrgJNE
echo "[1/3] Verificando conectividad con la red Hyperledger Fabric..."
if ! nc -z localhost 7051 2>/dev/null && ! timeout 2 bash -c "</dev/tcp/localhost/7051" 2>/dev/null; then
    echo "Advertencia: El puerto 7051 (peer0.orgjne) podría no responder directamente vía bash TCP."
fi

# 2. Verificar dependencias
echo "[2/3] Verificando dependencias de Caliper y Fabric Gateway..."
if [ ! -d "node_modules/@hyperledger/caliper-cli" ]; then
    echo "Instalando paquetes de Caliper..."
    npm install
fi

# 3. Lanzar Caliper Benchmark Manager
echo "[3/3] Ejecutando escenarios de prueba definidos en benchmarks/votingBenchmark.yaml..."
npx caliper launch manager \
    --caliper-workspace ./ \
    --caliper-networkconfig networks/networkConfig.yaml \
    --caliper-benchconfig benchmarks/votingBenchmark.yaml \
    --caliper-flow-only-test

if [ -f "report.html" ]; then
    echo "=================================================================="
    echo ">>> BENCHMARK COMPLETADO CON ÉXITO <<<"
    echo "Reporte HTML generado en: $SCRIPT_DIR/report.html"
    echo "=================================================================="
else
    echo "Aviso: La ejecución finalizó. Verifique los logs generados."
fi
