# ==============================================================================
# SCRIPT DE APAGADO SEGURO DE SERVICIOS - SISTEMA VOTBIO (PowerShell)
# ==============================================================================
$ErrorActionPreference = "SilentlyContinue"

$rootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $rootDir

Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "               DETENIENDO INFRAESTRUCTURA Y SERVICIOS DE VOTBIO                 " -ForegroundColor Cyan
Write-Host "================================================================================" -ForegroundColor Cyan

# 1. Detener Backend
Write-Host "[1/2] Deteniendo Backend Express Gateway..." -ForegroundColor Yellow
$pidFile = "$rootDir\backend\backend.pid"
if (Test-Path $pidFile) {
    $pidToKill = Get-Content $pidFile
    Stop-Process -Id $pidToKill -Force -ErrorAction SilentlyContinue
    Remove-Item $pidFile -Force -ErrorAction SilentlyContinue
}

try {
    $portProcesses = Get-NetTCPConnection -LocalPort 3000 -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique
    foreach ($p in $portProcesses) {
        Stop-Process -Id $p -Force -ErrorAction SilentlyContinue
    }
} catch {}
Write-Host "✓ Backend Express detenido." -ForegroundColor Green

# 2. Detener Docker Containers
Write-Host "`n[2/2] Deteniendo contenedores Docker de Fabric v2.5..." -ForegroundColor Yellow
Set-Location "$rootDir\network"
docker compose stop
Write-Host "✓ Contenedores de Fabric detenidos sin alterar el ledger." -ForegroundColor Green

Write-Host "`n================================================================================" -ForegroundColor Green
Write-Host "          ✓ Todos los servicios de VotBio han sido detenidos con éxito.         " -ForegroundColor Green
Write-Host "================================================================================" -ForegroundColor Green
Write-Host "Para volver a iniciar todo el sistema y validarlo automáticamente, ejecute:"
Write-Host "  .\start-and-validate.ps1`n" -ForegroundColor Cyan
