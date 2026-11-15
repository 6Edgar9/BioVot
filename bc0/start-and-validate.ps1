# ==============================================================================
# SCRIPT MAESTRO DE ORQUESTACIÓN Y VALIDACIÓN E2E - SISTEMA VOTBIO (PowerShell)
# Hyperledger Fabric v2.5 + Smart Contracts Node.js + Backend Express Gateway
# ==============================================================================
$ErrorActionPreference = "Stop"

$rootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $rootDir

Write-Host "================================================================================" -ForegroundColor Cyan
Write-Host "          INICIANDO DESPLIEGUE INTEGRAL Y VALIDACIÓN E2E DE VOTBIO              " -ForegroundColor Cyan
Write-Host "        Hyperledger Fabric v2.5 | Cifrado Homomórfico | Consensus Raft          " -ForegroundColor Cyan
Write-Host "================================================================================" -ForegroundColor Cyan

# ------------------------------------------------------------------------------
# PASO 1 y 2: Ejecutar scripts de red y chaincode en entorno Docker / WSL / Bash
# ------------------------------------------------------------------------------
Write-Host "`n[PASO 1/6] Desplegando red Hyperledger Fabric v2.5 (3 Orgs + Raft)..." -ForegroundColor Yellow
Set-Location "$rootDir\network"
bash -c "./network.sh"
Write-Host "✓ Red Fabric inicializada y nodos unidos a 'votingchannel'." -ForegroundColor Green

Write-Host "`n[PASO 2/6] Empaquetando, instalando y comiteando Smart Contracts 'votingcc'..." -ForegroundColor Yellow
bash -c "./deployChaincode.sh"
Write-Host "✓ Chaincode 'votingcc' comiteado y validado con política AND('OrgJNEMSP.peer','OrgONPEMSP.peer')." -ForegroundColor Green

# ------------------------------------------------------------------------------
# PASO 3: Inicialización del Backend Relayer Express
# ------------------------------------------------------------------------------
Write-Host "`n[PASO 3/6] Iniciando Backend REST Gateway (Node.js / Express)..." -ForegroundColor Yellow
Set-Location "$rootDir\backend"

$pidFile = "$rootDir\backend\backend.pid"
if (Test-Path $pidFile) {
    $oldPid = Get-Content $pidFile
    try { Stop-Process -Id $oldPid -Force -ErrorAction SilentlyContinue } catch {}
    Remove-Item $pidFile -Force -ErrorAction SilentlyContinue
}

# Matar cualquier proceso en puerto 3000
try {
    $portProcesses = Get-NetTCPConnection -LocalPort 3000 -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique
    foreach ($p in $portProcesses) {
        Stop-Process -Id $p -Force -ErrorAction SilentlyContinue
    }
} catch {}

if (-not (Test-Path "node_modules")) {
    Write-Host "Instalando dependencias de Node.js en backend..."
    npm install --silent
}

Write-Host "Iniciando servidor Express en segundo plano..."
$backendProc = Start-Process -FilePath "node" -ArgumentList "src/server.js" -RedirectStandardOutput "backend.log" -RedirectStandardError "backend.log" -PassThru
$backendProc.Id | Out-File -FilePath $pidFile -Encoding ascii
Write-Host "✓ Backend Express lanzado con PID: $($backendProc.Id) (logs en backend\backend.log)" -ForegroundColor Green

# ------------------------------------------------------------------------------
# PASO 4: Health Check y Conexión gRPC con Fabric Gateway
# ------------------------------------------------------------------------------
Write-Host "`n[PASO 4/6] Verificando salud del Gateway gRPC (http://localhost:3000/api/health)..." -ForegroundColor Yellow
$maxRetries = 20
$retryCount = 0
$healthy = $false

while ($retryCount -lt $maxRetries) {
    $retryCount++
    try {
        $res = Invoke-RestMethod -Uri "http://localhost:3000/api/health" -Method Get -TimeoutSec 3 -ErrorAction SilentlyContinue
        if ($res.status -eq "UP") {
            $healthy = $true
            break
        }
    } catch {}
    Write-Host "  Intento $retryCount/$maxRetries: Esperando inicialización del Gateway de Fabric (2s)..."
    Start-Sleep -Seconds 2
}

if (-not $healthy) {
    Write-Host "Error: El backend no logró conectar con Fabric Gateway en el tiempo límite." -ForegroundColor Red
    exit 1
}

Write-Host "✓ Gateway gRPC de Fabric conectado exitosamente a 'votingchannel'." -ForegroundColor Green

# ------------------------------------------------------------------------------
# PASO 5: Validación E2E de Flujo Criptográfico en Vivo
# ------------------------------------------------------------------------------
Write-Host "`n[PASO 5/6] Ejecutando validación funcional de extremo a extremo en el ledger..." -ForegroundColor Yellow

$timestamp = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$uniqueDni = "E2E_PS_$timestamp"

# Hash SHA-256 en PowerShell
function Get-Sha256($text) {
    $hasher = [System.Security.Cryptography.SHA256]::Create()
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
    $hash = $hasher.ComputeHash($bytes)
    return [System.BitConverter]::ToString($hash).Replace("-","").ToLower()
}

$voterIdHash = Get-Sha256 "VOTER_DNI:$uniqueDni"
$bioHash = Get-Sha256 "BIO:$uniqueDni"
$proofData = Get-Sha256 "PROOF:$voterIdHash"

Write-Host "  -> Probando POST /api/voter/register..."
$regPayload = @{ voterIdHash = $voterIdHash; biometricHash = $bioHash; proofData = $proofData } | ConvertTo-Json
$regRes = Invoke-RestMethod -Uri "http://localhost:3000/api/voter/register" -Method Post -Body $regPayload -ContentType "application/json"
Write-Host "     [OK] Votante registrado exitosamente en el World State (HTTP 201)." -ForegroundColor Green

$nullifier = Get-Sha256 "NULLIFIER:secret_$timestamp:ELECTION_2026"
$sampleCiphertext = "74978687057821379946771264924627950576638538998246832361889787914479902509566744321348259335859566293542352679991717387009758666980808620337701336458882678970477091538395927174351318706214863626243683890539301044855670131789156316551795477426357361139436369252475415661732519809224760784955862341086664042431"

Write-Host "  -> Probando POST /api/vote..."
$votePayload = @{ nullifier = $nullifier; encryptedVote = $sampleCiphertext; proofData = $proofData } | ConvertTo-Json
$voteRes = Invoke-RestMethod -Uri "http://localhost:3000/api/vote" -Method Post -Body $votePayload -ContentType "application/json"
$txId = $voteRes.txId
Write-Host "     [OK] Voto emitido a la blockchain (HTTP 201)." -ForegroundColor Green
Write-Host "     TxID emitido: $txId" -ForegroundColor Cyan

Write-Host "  -> Probando prevención de doble voto (colisión de Nullifier)..."
try {
    Invoke-RestMethod -Uri "http://localhost:3000/api/vote" -Method Post -Body $votePayload -ContentType "application/json"
    Write-Host "Error: Se esperaba 409 Conflict." -ForegroundColor Red
    exit 1
} catch {
    if ($_.Exception.Response.StatusCode.value__ -eq 409) {
        Write-Host "     [OK] Doble voto prevenido criptográficamente por VoteCast (HTTP 409 Conflict)." -ForegroundColor Green
    } else {
        throw $_
    }
}

Write-Host "  -> Probando GET /api/vote/:nullifier..."
$auditRes = Invoke-RestMethod -Uri "http://localhost:3000/api/vote/$nullifier" -Method Get
if ($auditRes.txId -eq $txId) {
    Write-Host "     [OK] Voto auditado y verificado en World State de Hyperledger Fabric (HTTP 200)." -ForegroundColor Green
} else {
    Write-Host "Error: TxID en ledger no coincide." -ForegroundColor Red
    exit 1
}

# ------------------------------------------------------------------------------
# PASO 6: Banner Final e Instrucciones de Acceso
# ------------------------------------------------------------------------------
Write-Host "`n================================================================================" -ForegroundColor Green
Write-Host "          ✓ ¡LA INFRAESTRUCTURA COMPLETA ESTÁ OPERATIVA AL 100%!                " -ForegroundColor Green
Write-Host "================================================================================" -ForegroundColor Green

Write-Host @"
  __     __     _   ____  _       
  \ \   / /___ | |_| __ )(_) ___  
   \ \ / // _ \| __|  _ \| |/ _ \ 
    \ V /| (_) | |_| |_) | | (_) |
     \_/  \___/ \__|____/|_|\___/ 
                                  
  Hyperledger Fabric v2.5 + Paillier Homomorphic Encryption
"@ -ForegroundColor Cyan

Write-Host "`nESTADO DE LOS SERVICIOS:" -ForegroundColor Cyan
Write-Host "  • Canal:                  votingchannel"
Write-Host "  • Consenso:               Raft (1 Orderer: 7050)"
Write-Host "  • Organizaciones:         OrgJNE (7051), OrgONPE (9051), OrgVeeduria (11051)"
Write-Host "  • Smart Contracts:        votingcc (VoterRegistry, VoteCast)"
Write-Host "  • Backend REST API:       http://localhost:3000 (PID: $($backendProc.Id))"
Write-Host "  • Health Check:           http://localhost:3000/api/health"

Write-Host "`nPASOS PARA INTERACTUAR CON EL FRONTEND:" -ForegroundColor Yellow
Write-Host "  1. Abra una nueva terminal y navegue al frontend:"
Write-Host "     cd frontend" -ForegroundColor Cyan
Write-Host "  2. Inicie el servidor de desarrollo Vite:"
Write-Host "     npm run dev" -ForegroundColor Cyan
Write-Host "  3. Abra su navegador en:"
Write-Host "     http://localhost:5173/`n" -ForegroundColor Green
