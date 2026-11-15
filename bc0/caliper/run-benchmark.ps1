# ==============================================================================
# Script PowerShell de Ejecución Automatizada de Hyperledger Caliper v0.6
# ==============================================================================
$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $scriptDir

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host ">>> INICIANDO BENCHMARK DE RENDIMIENTO (HYPERLEDGER CALIPER) <<<" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

Write-Host "[1/2] Verificando dependencias en /caliper..." -ForegroundColor Yellow
if (-not (Test-Path "node_modules/@hyperledger/caliper-cli")) {
    npm install
}

Write-Host "[2/2] Ejecutando Caliper launch manager..." -ForegroundColor Yellow
npx caliper launch manager `
    --caliper-workspace ./ `
    --caliper-networkconfig networks/networkConfig.yaml `
    --caliper-benchconfig benchmarks/votingBenchmark.yaml `
    --caliper-flow-only-test

if (Test-Path "report.html") {
    Write-Host "==================================================================" -ForegroundColor Green
    Write-Host ">>> BENCHMARK COMPLETADO CON ÉXITO <<<" -ForegroundColor Green
    Write-Host "Reporte generado: $scriptDir\report.html" -ForegroundColor Green
    Write-Host "==================================================================" -ForegroundColor Green
}
