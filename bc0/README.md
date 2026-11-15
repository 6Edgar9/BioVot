# VotBio: Sistema de Votación Electrónica Remota con Cifrado Homomórfico y Ledger Distribuido

[![Hyperledger Fabric](https://img.shields.io/badge/Hyperledger%20Fabric-v2.5%20LTS-2F3134?logo=hyperledger&logoColor=white)](https://www.hyperledger.org/projects/fabric)
[![Node.js](https://img.shields.io/badge/Node.js-v18%2B%20LTS-339933?logo=nodedotjs&logoColor=white)](https://nodejs.org/)
[![React](https://img.shields.io/badge/React-18%20%2B%20Vite-61DAFB?logo=react&logoColor=black)](https://react.dev/)
[![Caliper](https://img.shields.io/badge/Hyperledger%20Caliper-v0.6.0-orange)](https://hyperledger.github.io/caliper/)
[![License](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

> **Prototipo de Investigación y Tesis de Grado**  
> Implementación real de extremo a extremo de un sistema de voto electrónico con anonimato estricto, computación homomórfica aditiva (Paillier) en navegador y auditoría de inmutabilidad sobre una red de consorcio permissioned (Hyperledger Fabric v2.5 con consenso Raft).

---

## 📌 Tabla de Contenidos

- [Resumen del Sistema](#-resumen-del-sistema)
- [Arquitectura y Pilares de Seguridad](#-arquitectura-y-pilares-de-seguridad)
- [Stack Tecnológico](#-stack-tecnológico)
- [Requisitos Previos del Sistema](#-requisitos-previos-del-sistema)
- [Guía de Inicio Rápido (Quickstart)](#-guía-de-inicio-rápido-quickstart)
- [Flujo de la Aplicación (E2E)](#-flujo-de-la-aplicación-e2e)
- [Endpoints de la API REST (Backend Relayer)](#-endpoints-de-la-api-rest-backend-relayer)
- [Pruebas de Rendimiento (Hyperledger Caliper)](#-pruebas-de-rendimiento-hyperledger-caliper)
- [Documentación Adicional](#-documentación-adicional)

---

## 🔬 Resumen del Sistema

El sistema **VotBio** resuelve el dilema fundamental del voto electrónico digital: **¿Cómo garantizar la verificabilidad pública e inmutabilidad de los sufragios sin vulnerar el secreto del voto ni permitir la coacción o compra de votos?**

La solución implementa una separación criptográfica estricta entre la **identidad ciudadana** y la **boleta electoral**:
1. **Padrón de Elegibilidad**: Los electores se registran validando su identidad y datos biométricos simulados, almacenándose únicamente su hash unidireccional `voterIdHash` en el contrato `VoterRegistry`.
2. **Cifrado Homomórfico en Cliente**: La opción seleccionada ($m \in \{1, 2, 3\}$) se cifra en el navegador del votante utilizando el criptosistema de **Paillier (512 bits / 1024 bits)** con aritmética nativa de `BigInt`.
3. **Nullifier Anti-Doble Voto**: El navegador genera un identificador determinista único:
   $$\text{Nullifier} = \text{SHA-256}(\text{voterSecret} \parallel \text{electionId})$$
4. **Relayer & Consorcio Distribuido**: El backend Express actúa como relayer desacoplado firmando los sobres de transacción gRPC con identidad administrativa (`OrgJNEMSP`). El contrato `VoteCast` valida que el Nullifier no haya sido registrado previamente, garantizando que un elector vote exactamente una vez sin asociar jamás su DNI a la papeleta.
5. **Aditividad Homomórfica y Escrutinio Ciego**: Todos los votos cifrados se pueden agregar homomórficamente multiplicando sus ciphertexts en el ledger ($E(m_1) \cdot E(m_2) \pmod{n^2} = E(m_1 + m_2)$), permitiendo el conteo final descifrando únicamente el total agregado sin revelar sufragios individuales.

---

## 🏛 Arquitectura y Pilares de Seguridad

```
+-----------------------------------------------------------------------------------+
|                            CLIENTE (Navegador Web)                                |
|  - Web Crypto API (SHA-256) -> Generación de Nullifier local                      |
|  - paillier-bigint -> Cifrado homomórfico c = g^m * r^n mod n^2                   |
|  - Zero-Knowledge Commitment -> Proof de consistencia de papeleta                 |
+-----------------------------------------------------------------------------------+
                                          |
                              HTTP JSON Payload Anónimo
                      { nullifier, encryptedVote, proofData }
                                          v
+-----------------------------------------------------------------------------------+
|                        BACKEND RELAYER (Express + gRPC)                           |
|  - Desacoplamiento de identidad de red                                            |
|  - Firma administrativa con @hyperledger/fabric-gateway (OrgJNEMSP)               |
+-----------------------------------------------------------------------------------+
                                          |
                                gRPC TLS Mutuo (Port 7051)
                                          v
+-----------------------------------------------------------------------------------+
|               RED HYPERLEDGER FABRIC v2.5 ('votingchannel')                       |
|  • Orderer Org: 1 nodo Raft (orderer.example.com:7050)                            |
|  • OrgJNE:     peer0.orgjne.example.com (7051)      [Endorser]                   |
|  • OrgONPE:    peer0.orgonpe.example.com (9051)     [Endorser]                   |
|  • OrgVeeduría: peer0.orgveeduria.example.com (11051) [Auditor / Ledger Mirror]   |
|  • Smart Contracts: 'votingcc' con política AND('OrgJNEMSP.peer','OrgONPEMSP.peer')|
+-----------------------------------------------------------------------------------+
```

---

## 🛠 Stack Tecnológico

| Capa | Tecnologías | Descripción |
| :--- | :--- | :--- |
| **Distributed Ledger** | Hyperledger Fabric v2.5 LTS | Red de consorcio permisionada con canal privado `votingchannel`. |
| **Consenso** | Raft (CFT / Crash Fault Tolerant) | Clúster de ordenamiento distribuido basado en etcd/raft. |
| **Smart Contracts** | Node.js Contract API | Contratos `VoterRegistry` y `VoteCast` ejecutados en contenedores aislados. |
| **Criptografía Cliente** | `paillier-bigint` + Web Crypto API | Cifrado homomórfico aditivo y generación determinista de hashes. |
| **Backend Gateway** | Express + `@hyperledger/fabric-gateway` | SDK oficial moderno para Fabric v2.5 conectado vía gRPC con TLS. |
| **Frontend Web** | React 18 + Vite (target `esnext`) | Cédula digital, visualizador de cifrado en tiempo real y auditoría. |
| **Benchmarking** | Hyperledger Caliper v0.6.0 | Marco oficial de evaluación de rendimiento, latencia y TPS bajo estrés. |

---

## 📋 Requisitos Previos del Sistema

- **Sistema Operativo**: Windows 11 (con WSL 2 habilitado) o distribución Linux (Ubuntu 20.04/22.04 LTS).
- **Docker & Docker Compose**: Docker Desktop con motor WSL 2 activo y soporte para volúmenes de Linux.
- **Node.js**: Versión 18.x o superior LTS (recomendado Node 18, 20 o 24).
- **Git**: Con soporte para utilidades de consola Bash.
- **Puertos Libres**: 7050, 7051, 7052, 7053, 9051, 9052, 11051, 11052, 3000, 5173.

---

## 🚀 Guía de Inicio Rápido (Quickstart)

El proyecto incluye scripts maestros de orquestación automatizada que ejecutan la limpieza, generación criptográfica, despliegue de contratos y comprobación de salud en un único comando.

### Opción A: Ejecución en Windows (PowerShell)

1. Abra una terminal de **PowerShell** en la raíz del proyecto (`bc`):
   ```powershell
   .\start-and-validate.ps1
   ```
2. Una vez completada la validación de la red y el backend, abra una segunda terminal e inicie el frontend:
   ```powershell
   cd frontend
   npm run dev
   ```
3. Abra su navegador web en: **`http://localhost:5173/`**

### Opción B: Ejecución en Linux / WSL (Bash)

1. En una terminal de consola Bash o WSL:
   ```bash
   ./start-and-validate.sh
   ```
2. En una segunda terminal, inicie la interfaz web:
   ```bash
   cd frontend
   npm run dev
   ```
3. Abra su navegador web en: **`http://localhost:5173/`**

### Apagado Seguro de la Infraestructura

Para detener todos los servicios de forma limpia (preservando los datos del ledger para futuras consultas):
- En Linux / WSL: `./stop-all.sh`
- En PowerShell: `.\stop-all.ps1`

---

## 🗳 Flujo de la Aplicación (E2E)

La interfaz gráfica en `http://localhost:5173/` ofrece un recorrido paso a paso diseñado para demostraciones y sustentaciones académicas:

1. **Pantalla 1 - Padrón y Registro**:
   - Ingreso del DNI y generación de clave secreta local (`voterSecret`).
   - Envío de hashes unidireccionales a `POST /api/voter/register`.
2. **Pantalla 2 - Cabina de Votación (Cédula Digital)**:
   - Selección de candidato (Lista A, Lista B o Voto en Blanco).
   - **Visualizador Criptográfico en Vivo**: Demuestra en tiempo real cómo el navegador genera el Nullifier y el ciphertext Paillier (cadena decimal de 308 dígitos) antes de salir a la red.
   - Envío a `POST /api/vote`.
   - **Prevención de Doble Voto**: Si el usuario intenta votar nuevamente con la misma clave, la interfaz captura el código **HTTP 409 Conflict** y muestra una alerta visual de bloqueo criptográfico por el smart contract.
3. **Pantalla 3 - Constancia Digital y Auditoría en Ledger**:
   - Muestra el **Transaction ID real emitido por Hyperledger Fabric**.
   - Botón **"Auditar en Ledger"**: Consulta en vivo a `GET /api/vote/:nullifier` recuperando el bloque y el timestamp sellado en la blockchain.
4. **Pantalla 4 - Laboratorio Homomórfico**:
   - Permite ingresar dos votos $m_1$ y $m_2$, multiplicarlos en espacio cifrado ($c_{total} = c_1 \cdot c_2 \pmod{n^2}$) y descifrar la suma agregada verificando $1 + 2 = 3$ sin revelar los votos individuales.

---

## 🌐 Endpoints de la API REST (Backend Relayer)

| Método | Endpoint | Descripción | Código Éxito | Código Error |
| :--- | :--- | :--- | :---: | :---: |
| `GET` | `/api/health` | Estado del Gateway Fabric y canal activo | 200 OK | 503 Service Unavailable |
| `POST` | `/api/voter/register` | Registro de elegibilidad ciudadana | 201 Created | 409 Conflict (Ya registrado) |
| `POST` | `/api/vote` | Emisión anónima de voto cifrado | 201 Created (TxID) | 409 Conflict (Doble voto) |
| `GET` | `/api/vote/:nullifier` | Consulta y auditoría de voto en ledger | 200 OK | 404 Not Found |

---

## 📊 Pruebas de Rendimiento (Hyperledger Caliper)

El directorio `/caliper` contiene el marco de evaluación de rendimiento configurado con el conector nativo `PeerGateway` de Fabric v2.5.

Para ejecutar los benchmarks:
```bash
cd caliper
./run-benchmark.sh    # En Linux/WSL
# o .\run-benchmark.ps1 en PowerShell
```

Resultados empíricos obtenidos en entorno local:
- **Tasa de Éxito**: **100%** de transacciones exitosas sin fallos bajo carga.
- **Throughput Máximo de Escritura**: **35.1 TPS** bajo estrés transaccional de 50 TPS.
- **Throughput de Auditoría de Lectura**: **50.0 TPS** con una latencia media de **10 milisegundos**.
- El reporte interactivo completo con gráficos se genera automáticamente en [`caliper/report.html`](caliper/report.html).

---

## 📚 Documentación Adicional

- [Arquitectura Detallada y Protocolo Criptográfico](docs/ARCHITECTURE.md)
- [Manual de Benchmarking y Métricas Caliper](docs/BENCHMARKING.md)
- [Estructura de Directorios del Repositorio](docs/DIRECTORY_STRUCTURE.md)

---

## 📄 Licencia

Este proyecto ha sido desarrollado como trabajo de investigación y prototipo de tesis bajo la licencia MIT.
