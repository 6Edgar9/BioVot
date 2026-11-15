# Estructura del Repositorio VotBio

Esta guía documenta la organización del código fuente, la función técnica de cada módulo y el propósito de cada directorio para orientar a jurados, investigadores y evaluadores de tesis.

---

## 🌳 Árbol Jerárquico del Proyecto

```text
bc/
├── README.md                          # Documentación maestra y guía de inicio rápido (Quickstart)
├── .gitignore                         # Reglas de exclusión de Git (dependencias, logs, binarios)
├── start-and-validate.sh              # Script maestro de orquestación y validación E2E (Linux/WSL)
├── start-and-validate.ps1             # Script maestro de orquestación y validación E2E (PowerShell)
├── stop-all.sh                        # Script de apagado limpio de servicios (Linux/WSL)
├── stop-all.ps1                       # Script de apagado limpio de servicios (PowerShell)
│
├── network/                           # INFRAESTRUCTURA HYPERLEDGER FABRIC v2.5
│   ├── docker-compose.yml             # Definición de contenedores: Orderer, 3 Peers, CLI y GoLevelDB
│   ├── crypto-config.yaml             # Definición de topología MSP para cryptogen (OrgJNE, OrgONPE, OrgVeeduria)
│   ├── configtx.yaml                  # Definición de perfiles de canal y clúster Raft (VotingChannel)
│   ├── network.sh                     # Script de inicialización de red, génesis, Raft join y channel join
│   └── deployChaincode.sh             # Script de ciclo de vida Fabric v2.x (package, install, approve, commit)
│
├── chaincode/                         # SMART CONTRACTS EN JAVASCRIPT (NODE.JS)
│   ├── package.json                   # Dependencias del chaincode (fabric-contract-api, mocha)
│   ├── index.js                       # Punto de entrada y exportación de contratos para Fabric runtime
│   ├── lib/
│   │   ├── voterRegistry.js           # Smart Contract de Padrón Electoral (registerVoter, isEligible)
│   │   └── voteCast.js                # Smart Contract de Votación y Conteo (castVote, getVote, getTally)
│   └── test/
│       └── chaincode.test.js          # Pruebas unitarias con mocks de ChaincodeStub y ClientIdentity
│
├── backend/                           # BACKEND RELAYER REST API (NODE.JS + EXPRESS)
│   ├── package.json                   # Dependencias: @hyperledger/fabric-gateway, @grpc/grpc-js, express
│   ├── .env                           # Variables de entorno: endpoints gRPC, rutas de certificados MSP
│   ├── test-api.sh                    # Suite de pruebas automatizadas con curl para endpoints REST
│   └── src/
│       ├── fabricService.js           # Conector gRPC con Fabric Gateway, firmador y relayer pattern
│       └── server.js                  # Servidor Express con endpoints /voter/register, /vote, /vote/:nullifier
│
├── frontend/                          # INTERFAZ DE USUARIO Y MOTOR CRIPTOGRÁFICO EN CLIENTE
│   ├── package.json                   # Dependencias: react, vite, paillier-bigint, axios, lucide-react
│   ├── vite.config.js                 # Configuración de Vite con target esnext y soporte nativo de BigInt
│   ├── index.html                     # Plantilla HTML con tipografía Inter y JetBrains Mono
│   ├── test-e2e-crypto.js             # Script de pruebas automatizadas cliente-backend y homomorfismo
│   └── src/
│       ├── main.jsx                   # Punto de entrada de React 18
│       ├── App.jsx                    # Orquestador de vistas, pestañas y estado compartido
│       ├── index.css                  # Sistema de diseño con glassmorphism, temas oscuros y animaciones
│       ├── utils/
│       │   └── cryptoUtils.js         # Motor criptográfico: Web Crypto SHA-256, Nullifier, Paillier 512-bit
│       └── components/
│           ├── Navbar.jsx             # Barra superior con monitor de salud de red y selector de vistas
│           ├── VoterRegistration.jsx  # Pantalla 1: Padrón, simulación biométrica y registro en Fabric
│           ├── VotingBooth.jsx        # Pantalla 2: Cédula digital, visualizador de cifrado y alerta 409
│           ├── AuditReceipt.jsx       # Pantalla 3: Constancia digital con TxID real y auditoría en ledger
│           └── HomomorphicDemo.jsx    # Pantalla 4: Laboratorio interactivo de aditividad homomórfica
│
├── caliper/                           # MARCO DE EVALUACIÓN DE RENDIMIENTO (BENCHMARKING)
│   ├── package.json                   # Dependencias oficiales: @hyperledger/caliper-cli v0.6.0 + Fabric Gateway
│   ├── run-benchmark.sh               # Script ejecutable de lanzamiento para Linux / WSL / Bash
│   ├── run-benchmark.ps1              # Script ejecutable de lanzamiento para Windows PowerShell
│   ├── report.html                    # Reporte oficial generado por Caliper con métricas y gráficas
│   ├── networks/
│   │   ├── networkConfig.yaml         # Mapeo de organizaciones, identidades y canales para Caliper
│   │   ├── connection-orgjne.yaml     # Perfil de conexión gRPC TLS para OrgJNE
│   │   ├── connection-orgonpe.yaml    # Perfil de conexión gRPC TLS para OrgONPE
│   │   └── connection-orgveeduria.yaml# Perfil de conexión gRPC TLS para OrgVeeduria
│   ├── benchmarks/
│   │   └── votingBenchmark.yaml       # Configuración de rondas (10, 25 y 50 TPS) y observadores
│   └── workloads/
│       ├── registerVoterWorkload.js   # Generador de carga transaccional para registro de padrón
│       ├── castVoteWorkload.js        # Generador de carga para emisión masiva de votos homomórficos
│       └── getVoteWorkload.js         # Generador de carga para auditoría concurrente de lectura
│
└── docs/                              # DOCUMENTACIÓN ACADÉMICA Y TÉCNICA PARA TESIS
    ├── ARCHITECTURE.md                # Topología de consorcio, diagramas Mermaid y bases matemáticas
    ├── BENCHMARKING.md                # Metodología de pruebas de estrés, resultados de latencia y TPS
    └── DIRECTORY_STRUCTURE.md         # Este documento: guía detallada de componentes y archivos
```

---

## 🔍 Descripción Detallada por Componente

### 1. Directorio `/network`
Contiene la infraestructura de la red permisionada:
- **`docker-compose.yml`**: Define 5 contenedores principales:
  * `orderer.example.com` (Puerto 7050 / Admin 7053).
  * `peer0.orgjne.example.com` (Puerto 7051 / Chaincode 7052).
  * `peer0.orgonpe.example.com` (Puerto 9051 / Chaincode 9052).
  * `peer0.orgveeduria.example.com` (Puerto 11051 / Chaincode 11052).
  * `cli` (Contenedor de administración con herramientas de Fabric).
- **`network.sh`**: Automatiza la creación limpia de la red, generación de certificados criptográficos (`cryptogen`), bloque génesis (`configtxgen`), unión de nodos mediante `osnadmin` y join de peers a `votingchannel`.
- **`deployChaincode.sh`**: Ejecuta los cuatro pasos del ciclo de vida de chaincode en Fabric 2.x: empaquetado (`peer lifecycle chaincode package`), instalación en los 3 peers, aprobación por las organizaciones requeridas y confirmación de commit en el canal.

### 2. Directorio `/chaincode`
Aloja los Smart Contracts implementados sobre `fabric-contract-api`:
- **`voterRegistry.js`**: Administra el padrón de ciudadanos autorizados. Valida que el invocador posea el rol de Administrador electoral (`OU=admin`) antes de persistir el registro `{ voterIdHash, biometricHash, isEligible: true }`.
- **`voteCast.js`**: Procesa la emisión de sufragios con anonimato estricto. **No recibe ni almacena ningún dato de identidad personal**. Valida la unicidad del `nullifier`; si detecta un duplicado, lanza la excepción `DOUBLE_VOTING_DETECTED`. Permite la consulta de auditoría con `getVote` y la totalización con `getTally`.
- **`test/chaincode.test.js`**: Suite de 6 pruebas unitarias que simulan el comportamiento del ledger en memoria con Mocha.

### 3. Directorio `/backend`
Implementa la API REST desacoplada que actúa como **Relayer institucional**:
- **`fabricService.js`**: Utiliza el SDK moderno `@hyperledger/fabric-gateway` para establecer conexiones gRPC seguras con TLS sobre `peer0.orgjne.example.com:7051`. Genera credenciales firmadas para desacoplar al elector de la red.
- **`server.js`**: Expone las rutas RESTful:
  * `POST /api/voter/register`: Registra al votante en el padrón.
  * `POST /api/vote`: Emite el voto anónimo y captura errores de colisión devolviendo HTTP 409.
  * `GET /api/vote/:nullifier`: Recupera la constancia inmutable del ledger.
  * `GET /api/health`: Monitorea el estado de la conexión con la red Fabric.

### 4. Directorio `/frontend`
Interfaz web moderna de cédula de sufragio y auditoría:
- **`cryptoUtils.js`**: Implementa la criptografía en el cliente:
  * Cálculo de hashes SHA-256 nativos mediante `window.crypto.subtle`.
  * Generación determinista de Nullifiers anti-doble voto.
  * Cifrado homomórfico con `paillier-bigint` (clave de 512 bits) usando aritmética nativa de `BigInt`.
  * Adición homomórfica $c_{sum} = c_1 \cdot c_2 \pmod{n^2}$ y descifrado de verificación.
- **Componentes React**:
  * `VoterRegistration.jsx`: Pantalla 1 (Padrón y acreditación).
  * `VotingBooth.jsx`: Pantalla 2 (Cabina de votación y visualizador de cifrado).
  * `AuditReceipt.jsx`: Pantalla 3 (Constancia digital con TxID y consulta en vivo al ledger).
  * `HomomorphicDemo.jsx`: Pantalla 4 (Laboratorio interactivo de suma homomórfica).

### 5. Directorio `/caliper`
Entorno de benchmarking de rendimiento con Hyperledger Caliper v0.6.0:
- **`networkConfig.yaml`**: Mapeo completo de las 3 organizaciones, identidades (`admin`, `User1`) y canales.
- **`votingBenchmark.yaml`**: Definición de los escenarios de prueba a 10 TPS, 25 TPS y 50 TPS.
- **`workloads/`**: Módulos que heredan de `WorkloadModuleBase` para simular tráfico concurrente representativo sobre `VoterRegistry` y `VoteCast`.
- **`report.html`**: Informe visual generado automáticamente con gráficos de latencia y rendimiento.

### 6. Scripts Maestros de Orquestación (Raíz)
- **`start-and-validate.sh` / `.ps1`**: Automatiza en una sola orden el levantamiento de la red, despliegue de contratos, inicio del backend, comprobación de salud por polling y ejecución de un ciclo E2E real en el ledger.
- **`stop-all.sh` / `.ps1`**: Detiene los procesos y suspende los contenedores preservando la base de datos de estado en volúmenes Docker.
