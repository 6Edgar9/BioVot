## 1. Experiencia del Usuario (El Flujo Frontend)

El ciudadano interactúa con un proceso diseñado para ser intuitivo, donde la complejidad criptográfica ocurre de forma invisible en su dispositivo móvil.

1. **Escaneo de Documento (NFC):** El elector acerca su DNI electrónico al lector NFC de su celular. La aplicación extrae los datos biográficos públicos y el certificado digital del chip sin necesidad de digitar nada.
2. **Prueba de Vida y Biometría Facial (Liveness Detection):** La cámara frontal se activa. El sistema le pide un microgesto (pestañear o sonreír) para evitar fraudes con fotografías. Se captura el rostro.
3. **Selección del Voto:** El elector visualiza a los candidatos y selecciona su opción.
4. **Cifrado Local:** Antes de que el voto salga del celular, la aplicación lo encripta matemáticamente (Cifrado Homomórfico) y genera una Prueba de Conocimiento Cero (ZKP).
5. **Confirmación:** El voto se envía a la red. Segundos después, la pantalla muestra un recibo criptográfico (basado en un Árbol de Merkle) confirmando que su voto ingresó a la urna, pero sin mostrar por quién votó.

## 2. El Motor Tras Bambalinas (El Flujo Backend y On-Chain)

Lo que ocurre en la infraestructura distribuida para garantizar escala nacional y seguridad inquebrantable.

1. **Oráculo Biométrico (Procesamiento Off-Chain):** La foto del usuario no viaja a la blockchain. Se envía a un microservicio aislado de Inteligencia Artificial. Este extrae el vector facial mediante Redes Neuronales Convolucionales (CNN), lo compara con el padrón electoral y devuelve una credencial de autorización.
2. **Generación del Nullifier:** Una vez autorizado, el API Gateway (Node.js) toma un hash del DNI y un secreto criptográfico para generar el "Nullifier". Esto es un identificador anónimo de que esa persona ya votó.
3. **Validación del Chaincode (Smart Contract):** El voto cifrado, la ZKP y el Nullifier llegan a Hyperledger Fabric. El *chaincode* ejecuta dos validaciones estrictas:
* Verifica la ZKP para asegurar que el contenido cifrado es un voto válido (ej. un `1` o un `0`) y no un número corrupto (ej. `500`).
* Consulta el *World State* (CouchDB) buscando el Nullifier. Si ya existe, rechaza la transacción por intento de doble voto. Si no existe, guarda el Nullifier y el voto cifrado.


4. **Consenso Raft:** Los nodos ordenadores empaquetan la transacción y la distribuyen al consorcio (ONPE, JNE, Universidades, Veedores Internacionales). El bloque se sella en el Ledger inmutable.
5. **Escrutinio Homomórfico:** Al cierre de urnas, un evento dispara la lectura de todos los votos cifrados. Hyperledger inyecta estos textos cifrados a **QoriCore** (el microservicio C++ nativo). QoriCore multiplica algebraicamente los cifrados y devuelve un único gran total encriptado.
6. **Desencriptación Distribuida:** Las autoridades electorales, que poseen fragmentos de la llave privada, se unen para descifrar ese único resultado final agregado.

## 3. Stack Tecnológico (La Infraestructura)

Para soportar millones de transacciones y cumplir con los estándares de grado empresarial, el sistema adopta una arquitectura de microservicios.

* **Aplicación Cliente:** **Flutter** (Dart). Ideal para consumir APIs nativas de hardware del celular (NFC y cámara en tiempo real) compilando nativamente para iOS y Android con un solo código base.
* **Oráculo Biométrico (QoriVision):** **Python** con **FastAPI**. Utiliza **OpenCV** y **PyTorch/TensorFlow** para ejecutar los modelos CNN (ResNet/FaceNet) de reconocimiento facial y *liveness detection*.
* **API Gateway & Middleware:** **Node.js** con **Express** o NestJS. Enruta el tráfico, maneja colas de peticiones y se comunica con el SDK de Hyperledger Fabric utilizando gRPC.
* **Red Blockchain:** **Hyperledger Fabric v2.5**. Red permisionada que elimina el costo de "gas". Utiliza **Raft** para el consenso CFT (Tolerancia a Fallas por Caída) y **CouchDB** para indexar y consultar el *World State*.
* **Contrato Inteligente (Chaincode):** **Go (Golang)**. Recomendado sobre Node.js para el *chaincode* por su tipado fuerte, velocidad de ejecución y manejo eficiente de la concurrencia dentro de los *peers* validadores al verificar las ZKPs.
* **Acelerador Criptográfico (QoriCore):** **C++17** con el framework **Crow** y la librería **GNU GMP**. Procesa la matemática pesada (módulo $N^2$) en memoria RAM a microsegundos de latencia.

## 4. Alcance y Restricciones (Lo que es y no es el proyecto)

**Incluido en el alcance:**

* Privacidad absoluta del elector: El voto se desvincula de la identidad justo en el momento en que se genera el Nullifier.
* Almacenamiento híbrido: La blockchain solo contiene *hashes*, ZKPs, Nullifiers y cifrados de Paillier. La PII (Información de Identificación Personal) e imágenes biométricas nunca tocan la cadena; se descartan o se guardan temporalmente en servidores centralizados bajo normativas de protección de datos.
* Escalabilidad masiva: Diseño orientado a microservicios que permite a orquestadores como Kubernetes multiplicar instancias de QoriCore o QoriVision según la demanda concurrente.

**Fuera del alcance (Restricciones deliberadas):**

* No es una blockchain pública (como Ethereum o Solana); los nodos validadores son exclusivamente entidades certificadas del Estado y observadores internacionales.
* No se desencriptan votos individuales. El sistema matemáticamente impide rastrear el sentido del voto de un DNI específico.

¿Qué parte del flujo te parece que requerirá mayor esfuerzo de desarrollo para priorizarla en nuestro siguiente paso arquitectónico?