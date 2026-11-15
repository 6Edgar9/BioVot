# Arquitectura del Sistema VotBio

Este documento detalla la arquitectura técnica, la topología de la red distribuida, el modelo de gobernanza de consenso y las bases matemáticas del protocolo criptográfico implementado en **VotBio**.

---

## 1. Topología de Red de Consorcio

El sistema opera sobre una red permisionada **Hyperledger Fabric v2.5** configurada sin canal de sistema legado (*channel participation API* con `osnadmin`) y gobernada por un consorcio de tres organizaciones electorales independientes y una entidad de ordenamiento:

```mermaid
graph TB
    subgraph "Orderer Cluster (CFT Raft)"
        ORD["orderer.example.com<br/>Port: 7050 (gRPC) / 7053 (Admin)<br/>Raft Consensus Node"]
    end

    subgraph "OrgJNE (Jurado Nacional de Elecciones)"
        PEER_JNE["peer0.orgjne.example.com<br/>Port: 7051<br/>Endorser & Ledger State"]
        CLI_JNE["CLI Tooling & MSP"]
    end

    subgraph "OrgONPE (Oficina Nacional de Procesos Electorales)"
        PEER_ONPE["peer0.orgonpe.example.com<br/>Port: 9051<br/>Endorser & Ledger State"]
    end

    subgraph "OrgVeeduria (Observación Electoral / Sociedad Civil)"
        PEER_VEED["peer0.orgveeduria.example.com<br/>Port: 11051<br/>Auditor & Ledger Mirror"]
    end

    subgraph "Canal Privado: votingchannel"
        ORD --- PEER_JNE
        ORD --- PEER_ONPE
        ORD --- PEER_VEED
        PEER_JNE <-.->|Gossip Protocol| PEER_ONPE
        PEER_ONPE <-.->|Gossip Protocol| PEER_VEED
    end
```

### Funciones y Roles del Consorcio

1. **OrgJNE (Jurado Nacional de Elecciones - `OrgJNEMSP`)**:
   - Actúa como ente rector y fiscalizador.
   - Aloja el peer endosante primario (`localhost:7051`).
   - Custodia las claves de administración para acreditación del padrón en `VoterRegistry`.
2. **OrgONPE (Oficina Nacional de Procesos Electorales - `OrgONPEMSP`)**:
   - Órgano ejecutor responsable del proceso de votación.
   - Aloja el segundo peer endosante obligatorio (`localhost:9051`).
3. **OrgVeeduria (Misión de Observación Electoral - `OrgVeeduriaMSP`)**:
   - Entidad veedora independiente (transparencia institucional).
   - Aloja un nodo validador y auditor (`localhost:11051`) que mantiene una copia completa y sincronizada del ledger en tiempo real, sin poder de veto en el endoso primario.
4. **Orderer Organization (`OrdererMSP`)**:
   - Nodo Raft (`orderer.example.com:7050`) encargado de empaquetar transacciones validadas en bloques criptográficos inmutables siguiendo un tiempo de lote (`BatchTimeout`) de 2 segundos.

---

## 2. Política de Endoso y Garantía de Consenso

Para cualquier transacción sobre el smart contract `votingcc`, la definición del ciclo de vida de Fabric exige la siguiente **política de endoso**:

$$\text{Endorsement Policy} = \mathbf{AND}('OrgJNEMSP.peer', 'OrgONPEMSP.peer')$$

### Implicancias de Seguridad:
- **Resistencia a Colusión Unilateral**: Ni el JNE ni la ONPE pueden registrar un votante o emitir un voto de manera aislada. Ambas organizaciones deben ejecutar la simulación del smart contract, validar la firma del relayer y firmar criptográficamente el conjunto de lectura/escritura (*read-write set*).
- **Inmutabilidad y No Repudio**: El nodo veedor (`OrgVeeduria`) verifica que cada bloque recibido contenga los dos avales digitales requeridos antes de comprometer el cambio en su base de datos de estado (*World State* GoLevelDB).

---

## 3. Diagrama de Flujo de Componentes de Extremo a Extremo

El siguiente diagrama de secuencia describe el flujo completo desde que el ciudadano interactúa con el navegador hasta que la transacción se almacena en el ledger:

```mermaid
sequenceDiagram
    autonumber
    actor Votante as Ciudadano (Navegador)
    participant UI as Frontend (React + Vite)
    participant Crypto as Motor Criptográfico (Cliente)
    participant Backend as Backend Relayer (Express)
    participant Gateway as Fabric Gateway (gRPC)
    participant Peers as Peers (JNE & ONPE)
    participant Raft as Orderer (Raft)
    participant Ledger as Ledger (World State)

    Note over Votante,Crypto: FASE 1: REGISTRO Y ACREDITACIÓN
    Votante->>UI: Ingresa DNI y Credencial
    UI->>Crypto: sha256(DNI) -> voterIdHash
    UI->>Backend: POST /api/voter/register { voterIdHash, biometricHash, proof }
    Backend->>Gateway: Invoca VoterRegistry:registerVoter (Firma OrgJNE Admin)
    Gateway->>Peers: Simulación y Endoso Dual
    Peers->>Raft: Envío de Transacción
    Raft->>Ledger: Bloque con voterIdHash persistido
    Ledger-->>Backend: 201 Created
    Backend-->>UI: Votante Acreditado en Padrón

    Note over Votante,Crypto: FASE 2: EMISIÓN ANÓNIMA Y CIFRADO
    Votante->>UI: Selecciona Opción Electoral (m)
    UI->>Crypto: 1. Genera Nullifier = SHA-256(voterSecret : electionId)
    UI->>Crypto: 2. Cifra Paillier: c = g^m * r^n mod n^2 (BigInt nativo)
    UI->>Crypto: 3. Genera Proof Commitment
    Note over UI,Backend: PAYLOAD ANÓNIMO (Sin DNI ni Clave Secreta)
    UI->>Backend: POST /api/vote { nullifier, encryptedVote, proofData }
    Backend->>Gateway: Invoca VoteCast:castVote (Relayer Pattern)
    Gateway->>Peers: Evalúa si Nullifier ya existe en State
    alt Nullifier NO existe en Ledger
        Peers->>Raft: Endoso exitoso (AND JNE/ONPE)
        Raft->>Ledger: Commit de papeleta inmutable y emisión de TxID
        Ledger-->>Backend: Devuelve TxID real
        Backend-->>UI: 201 Created { txId, nullifier }
        UI->>Votante: Despliega Constancia Digital con TxID
    else Colisión de Nullifier detectada
        Peers-->>Gateway: Error: DOUBLE_VOTING_DETECTED
        Gateway-->>Backend: Error interceptado
        Backend-->>UI: HTTP 409 Conflict ("Voto ya emitido")
        UI->>Votante: Alerta: Intento de doble voto bloqueado
    end

    Note over Votante,Ledger: FASE 3: AUDITORÍA DE CONFIANZA CERO
    Votante->>UI: Clic en "Auditar en Ledger"
    UI->>Backend: GET /api/vote/:nullifier
    Backend->>Gateway: Query VoteCast:getVote(nullifier)
    Gateway->>Ledger: Lectura directa del World State
    Ledger-->>Backend: Registro con Timestamp y TxID
    Backend-->>UI: Despliega bloque confirmado
```

---

## 4. Protocolo Criptográfico

### 4.1 Criptosistema Homomórfico de Paillier

El secreto del voto se protege mediante el criptosistema probabilístico de llave pública propuesto por Pascal Paillier (1999).

#### A. Generación de Par de Claves (Autoridad Electoral)
1. Se seleccionan dos números primos grandes $p$ y $q$ tales que:
   $$\gcd(pq, (p-1)(q-1)) = 1$$
2. Se computa el módulo RSA $n = p \cdot q$ y $\lambda = \text{mcm}(p-1, q-1)$.
3. Se define el generador $g = n + 1$ (variante eficiente de Paillier).
4. Se calcula:
   $$\mu = (L(g^\lambda \bmod n^2))^{-1} \bmod n, \quad \text{donde } L(u) = \frac{u - 1}{n}$$
- **Clave Pública (Publicada en la Red)**: $\text{PK} = (n, g)$.
- **Clave Privada (Custodiada bajo esquema de umbral por JNE/ONPE)**: $\text{SK} = (\lambda, \mu)$.

#### B. Cifrado en el Navegador del Elector (`cryptoUtils.js`)
Para una opción electoral $m \in \{1, 2, 3\}$, el cliente selecciona un factor aleatorio $r \in \mathbb{Z}_n^*$ y genera el ciphertext $c$:
$$c = g^m \cdot r^n \bmod n^2$$
Debido al factor de aleatoriedad $r$, dos electores que elijan el mismo candidato generarán **ciphers completamente distintos**, imposibilitando ataques de diccionario o vinculación de papeletas por análisis de frecuencia.

#### C. Propiedad Homomórfica Aditiva
Sean dos votos cifrados $c_1 = E(m_1)$ y $c_2 = E(m_2)$. Al multiplicar sus representaciones numéricas módulo $n^2$:
$$c_{\text{total}} = (c_1 \cdot c_2) \bmod n^2 = (g^{m_1} r_1^n) \cdot (g^{m_2} r_2^n) \bmod n^2 = g^{m_1 + m_2} (r_1 r_2)^n \bmod n^2$$
Al descifrar $c_{\text{total}}$ con la clave privada de la Autoridad:
$$D(c_{\text{total}}) = m_1 + m_2$$
**Resultado**: La mesa de sufragio o el contrato inteligente puede totalizar los votos sumando las cifras cifradas sin necesidad de conocer por quién votó cada ciudadano individual.

---

### 4.2 Prevención de Doble Voto mediante Nullifiers Deterministas

Para prevenir el doble sufragio sin registrar la identidad del elector junto a la papeleta, el protocolo utiliza el concepto de **Nullifiers**:

1. En el registro inicial, el votante recibe/genera una clave secreta privada $S_{\text{voter}}$ (mantenida exclusivamente en el cliente).
2. Al momento de votar, el cliente calcula de forma determinista mediante `window.crypto.subtle`:
   $$\text{Nullifier} = \text{SHA-256}(\text{PREFIX} \parallel S_{\text{voter}} \parallel \text{ElectionID})$$
3. El smart contract `VoteCast` verifica en el World State:
   ```javascript
   const voteKey = ctx.stub.createCompositeKey('VOTE', [nullifier]);
   const exists = await ctx.stub.getState(voteKey);
   if (exists && exists.length > 0) {
       throw new Error('DOUBLE_VOTING_DETECTED');
   }
   ```
4. **Propiedades**:
   - **Unicidad**: Una clave secreta sólo puede producir un único Nullifier para una elección determinada.
   - **Unidireccionalidad**: El Nullifier no revela la identidad del votante, su DNI ni el valor de la opción elegida.

---

### 4.3 Desacoplamiento de Identidad y Patrón Relayer

En las redes Hyperledger Fabric tradicionales, la identidad del cliente (el certificado X.509 de quien envía la transacción) queda estampada en el encabezado `Creator` de cada transacción. 

Para salvaguardar el anonimato:
- Los electores **no firman directamente transacciones gRPC con certificados personales vinculados a su persona natural**.
- En su lugar, el **Backend Relayer** actúa como intermediario de red:
  - Recibe el payload criptográfico anónimo `{ nullifier, encryptedVote, proofData }`.
  - Envuelve la transacción en un sobre de Fabric firmado con su credencial institucional de operador (`OrgJNEMSP`).
  - La red garantiza que la transacción es auténtica y proviene de un portal habilitado, mientras que el contenido interno de la papeleta está protegido por la criptografía homomórfica y el Nullifier.
