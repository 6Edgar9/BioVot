# Manual de Benchmarking de Rendimiento (Hyperledger Caliper v0.6)

Este documento describe la metodología, configuración y resultados empíricos de las pruebas de rendimiento y estrés transaccional realizadas sobre la red Hyperledger Fabric v2.5 utilizando el marco oficial **Hyperledger Caliper v0.6.0**.

---

## 1. Metodología de Evaluación

### 1.1 Objetivo Académico
Evaluar el comportamiento del sistema de votación electrónica bajo diferentes niveles de concurrencia transaccional para responder a las preguntas centrales de la tesis:
1. ¿Cuál es el impacto en la latencia y rendimiento (*throughput*) al procesar votos con **cifrado homomórfico Paillier de 308 dígitos decimales**?
2. ¿Cómo escala el clúster de consenso Raft (`orderer.example.com`) frente a tasas de envío crecientes de 10 TPS, 25 TPS y 50 TPS?
3. ¿Cuál es la latencia de respuesta para consultas públicas de auditoría ciudadana (`getVote`) en el *World State*?

### 1.2 Conector de Red Utilizado
Se configuró el adaptador nativo `PeerGateway` de Caliper, el cual utiliza la biblioteca oficial `@hyperledger/fabric-gateway` v1.7.0 y `@grpc/grpc-js` sobre canales TLS seguros con endpoints gRPC en `localhost:7051` (OrgJNE), `localhost:9051` (OrgONPE) y `localhost:11051` (OrgVeeduria).

---

## 2. Escenarios de Prueba (Fases de Evaluación)

El archivo de configuración [`caliper/benchmarks/votingBenchmark.yaml`](../caliper/benchmarks/votingBenchmark.yaml) define 3 fases compuestas por 5 rondas transaccionales:

```
Ronda 1: Padrón (registerVoter)  --> 50 Tx @ 10 TPS
Ronda 2a: Votación (castVote)     --> 50 Tx @ 10 TPS
Ronda 2b: Votación (castVote)     --> 75 Tx @ 25 TPS
Ronda 2c: Votación (castVote)     --> 100 Tx @ 50 TPS (Estrés)
Ronda 3: Auditoría (getVote)      --> 100 Tx @ 50 TPS (Lectura)
```

### Detalle de los Módulos de Carga (*Workloads*):
1. **Ronda 1 - Carga de Padrón (`workloads/registerVoterWorkload.js`)**:
   - Invoca `VoterRegistry:registerVoter`.
   - Genera hashes aleatorios de identidad (`voterIdHash`), biometría y elegibilidad.
   - Requiere identidad de Administrador de OrgJNE.
2. **Rondas 2a, 2b, 2c - Emisión de Votos Masiva (`workloads/castVoteWorkload.js`)**:
   - Invoca `VoteCast:castVote`.
   - Garantiza que cada Nullifier sea estrictamente único por transacción para evitar colisiones 409 deliberadas durante la medición de capacidad neta.
   - Incluye un ciphertext Paillier real de 308 dígitos decimales para medir el coste de serialización y almacenamiento en LevelDB.
3. **Ronda 3 - Auditoría de Lectura Masiva (`workloads/getVoteWorkload.js`)**:
   - Invoca `VoteCast:getVote` en modo evaluación de consulta (`readOnly: true`).
   - Pre-siembra registros en la fase de inicialización para garantizar que cada consulta acceda a registros existentes y mida el I/O real de disco.

---

## 3. Resultados Empíricos del Benchmark

Los siguientes datos corresponden a la ejecución en vivo generada por Caliper y consolidada en el reporte [`caliper/report.html`](../caliper/report.html):

### Tabla Resumen de Rendimiento (Consolidado Caliper)

| Fase / Ronda de Evaluación | Transacciones Totales | Éxito | Fallo | Tasa de Envío (*Send Rate*) | Latencia Mínima | Latencia Promedio | Latencia Máxima | *Throughput* Efectivo | Tasa de Éxito |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Ronda 1: Registro de Padrón** | 50 | 50 | 0 | **10.2 TPS** | 0.45 s | **2.07 s** | 3.94 s | **8.4 TPS** | **100.0%** |
| **Ronda 2a: Voto Masivo (10 TPS)** | 50 | 50 | 0 | **10.2 TPS** | 0.42 s | **1.55 s** | 2.44 s | **7.7 TPS** | **100.0%** |
| **Ronda 2b: Voto Masivo (25 TPS)** | 75 | 75 | 0 | **25.3 TPS** | 0.37 s | **1.54 s** | 2.37 s | **17.0 TPS** | **100.0%** |
| **Ronda 2c: Voto Masivo (50 TPS)** | 100 | 100 | 0 | **50.7 TPS** | 0.74 s | **1.64 s** | 2.62 s | **35.1 TPS** | **100.0%** |
| **Ronda 3: Auditoría en Ledger** | 100 | 100 | 0 | **50.2 TPS** | 0.00 s | **0.01 s (10 ms)** | 0.05 s | **50.0 TPS** | **100.0%** |

---

## 4. Análisis y Discusión de Resultados para la Tesis

### 4.1 Comportamiento de la Latencia de Escritura
- A lo largo de las Rondas 2a, 2b y 2c (al incrementar la tasa de 10 a 50 TPS), la **latencia promedio se mantuvo estable entre 1.54 s y 1.64 s**.
- Esta estabilidad confirma que el tiempo de confirmación no está limitado por la CPU de los peers ni por el tamaño del cifrado Paillier, sino por el parámetro `BatchTimeout: 2s` configurado en `configtx.yaml` del servicio de ordenamiento Raft. Los bloques se emiten cuando se alcanza el número máximo de transacciones (`MaxMessageCount: 10`) o cuando expira el temporizador de 2 segundos.

### 4.2 Escalabilidad del Throughput
- El rendimiento efectivo de escritura creció de forma casi lineal desde **7.7 TPS (a 10 TPS de entrada)** hasta **35.1 TPS (a 50 TPS de entrada)** sin experimentar saturación de memoria en GoLevelDB ni degradación de sockets gRPC.
- La tasa de transacciones fallidas se mantuvo en **0% en todos los escenarios**, confirmando la solidez de la política de endoso `AND('OrgJNEMSP.peer', 'OrgONPEMSP.peer')`.

### 4.3 Rendimiento de Consultas de Auditoría (Fase 3)
- La función de lectura `VoteCast:getVote` demostró una capacidad de procesamiento de **50.0 TPS** con una latencia promedio de **10 milisegundos (0.01 s)**.
- Este resultado es fundamental para demostrar que un portal de auditoría ciudadana masiva puede operar concurrentemente sin afectar el rendimiento transaccional del consenso principal.

---

## 5. Instrucciones para Reproducir los Benchmarks

### En Entornos Bash / Linux / WSL:
```bash
cd caliper
./run-benchmark.sh
```

### En Entornos Windows PowerShell:
```powershell
cd caliper
.\run-benchmark.ps1
```

El reporte HTML interactivo con gráficos de latencia se regenerará en:
```
caliper/report.html
```
