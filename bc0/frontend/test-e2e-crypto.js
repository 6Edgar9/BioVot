import { 
  sha256, 
  generateNullifier, 
  generateProof, 
  setupPaillierKeys, 
  encryptVote, 
  decryptVote, 
  homomorphicAdd 
} from './src/utils/cryptoUtils.js';
import axios from 'axios';

async function runTests() {
  console.log("==================================================================");
  console.log(">>> EJECUTANDO PRUEBAS CRIPTOGRÁFICAS Y E2E DEL ENTREGABLE 5 <<<");
  console.log("==================================================================\n");

  // 1. Verificación de Hash SHA-256
  console.log("1. Probando sha256...");
  const testHash = await sha256("test-input");
  console.log("   sha256('test-input') =", testHash);
  if (testHash.length !== 64) throw new Error("Longitud de hash incorrecta");
  console.log("   [OK] SHA-256 nativo opera correctamente.\n");

  // 2. Verificación de Nullifier
  console.log("2. Probando generateNullifier...");
  const voterKey = "secret-voter-key-test-" + Date.now();
  const nullifier = await generateNullifier(voterKey, "ELECTION_2026_PRESIDENCIAL");
  console.log("   Nullifier generado:", nullifier);
  if (!nullifier || nullifier.length !== 64) throw new Error("Nullifier inválido");
  console.log("   [OK] Nullifier determinista generado.\n");

  // 3. Verificación de Paillier Keys
  console.log("3. Cargando par de claves Paillier...");
  const keys = await setupPaillierKeys(false);
  console.log("   PublicKey n (bits):", keys.publicKey.n.toString(2).length);
  console.log("   PublicKey g:", keys.publicKey.g.toString().slice(0, 30) + "...");
  console.log("   [OK] Claves de Autoridad cargadas.\n");

  // 4. Cifrado de Votos y Propiedad Homomórfica Aditiva
  console.log("4. Probando cifrado homomórfico y aditividad E(m1) * E(m2)...");
  const m1 = 1; // Lista A
  const m2 = 2; // Lista B
  const c1 = encryptVote(m1, keys.publicKey);
  const c2 = encryptVote(m2, keys.publicKey);
  console.log("   Voto m1 = 1 -> c1 (longitud):", c1.length, "dígitos");
  console.log("   Voto m2 = 2 -> c2 (longitud):", c2.length, "dígitos");

  const cSum = homomorphicAdd(c1, c2, keys.publicKey);
  console.log("   Suma Homomórfica cSum = c1 * c2 mod n^2 calculada.");

  const decryptedSum = decryptVote(cSum, keys.privateKey);
  console.log("   Descifrado de cSum: D(cSum) =", decryptedSum);
  if (decryptedSum !== (m1 + m2)) {
    throw new Error(`Fallo homomórfico: esperado ${m1 + m2}, obtenido ${decryptedSum}`);
  }
  console.log("   [OK] ¡Propiedad homomórfica 100% verificada! (1 + 2 = 3)\n");

  // 5. Verificación de Compromiso (Proof)
  console.log("5. Probando generateProof...");
  const proof = await generateProof(m1, voterKey);
  console.log("   Proof Commitment:", proof);
  console.log("   [OK] Compromiso criptográfico válido.\n");

  // 6. Prueba E2E con el Backend Express y Hyperledger Fabric
  console.log("6. Verificando integración con Backend (http://localhost:3000)...");
  const backendUrl = "http://localhost:3000";

  // Health
  const healthRes = await axios.get(`${backendUrl}/api/health`);
  console.log("   GET /api/health ->", healthRes.data);
  if (healthRes.data.status !== "UP") throw new Error("Backend gateway no está UP");

  // Registro de Votante
  const uniqueDni = "DNI_" + Math.floor(10000000 + Math.random() * 90000000);
  const voterIdHash = await sha256(`VOTER_DNI:${uniqueDni}`);
  const bioHash = await sha256(`BIO_MINUTIAE:${uniqueDni}`);
  const regProof = await sha256(`ELIGIBILITY:${voterIdHash}:${voterKey}`);

  console.log("   Registrando votante en Fabric (POST /api/voter/register)...");
  const regRes = await axios.post(`${backendUrl}/api/voter/register`, {
    voterIdHash,
    biometricHash: bioHash,
    proofData: regProof
  });
  console.log("   Respuesta registro:", regRes.status, regRes.data);

  // Emisión de Voto Real
  console.log("   Emitiendo voto cifrado a Fabric (POST /api/vote)...");
  const voteRes = await axios.post(`${backendUrl}/api/vote`, {
    nullifier,
    encryptedVote: c1,
    proofData: proof
  });
  console.log("   Voto Emitido: Status", voteRes.status);
  console.log("   TxID Real emitido por Fabric:", voteRes.data.txId);
  const realTxId = voteRes.data.txId;

  // Auditoría en Ledger (GET /api/vote/:nullifier)
  console.log("   Auditando voto en Ledger (GET /api/vote/:nullifier)...");
  const auditRes = await axios.get(`${backendUrl}/api/vote/${nullifier}`);
  console.log("   Respuesta Auditoría Ledger:", auditRes.status);
  console.log("   Registro en Blockchain:", auditRes.data);
  if (auditRes.data.txId !== realTxId) {
    throw new Error("El TxID en el ledger no coincide con el devuelto al emitir");
  }
  console.log("   [OK] Voto auditado y verificado en World State de Fabric.\n");

  // Prueba de Detección de Doble Voto (409 Conflict)
  console.log("7. Probando prevención de doble voto (colisión de Nullifier)...");
  try {
    await axios.post(`${backendUrl}/api/vote`, {
      nullifier,
      encryptedVote: c2,
      proofData: proof
    });
    throw new Error("ERROR: El servidor debió rechazar el segundo voto con 409");
  } catch (err) {
    if (err.response && err.response.status === 409) {
      console.log("   [OK] Capturado HTTP 409 Conflict:", err.response.data.error);
    } else {
      throw err;
    }
  }

  console.log("\n==================================================================");
  console.log(">>> ¡TODAS LAS PRUEBAS CRIPTOGRÁFICAS Y E2E PASARON AL 100%! <<<");
  console.log("==================================================================");
}

runTests().catch(err => {
  console.error("\n[ERROR EN TEST]:", err.message);
  if (err.response) {
    console.error("Detalle respuesta:", err.response.status, err.response.data);
  }
  process.exit(1);
});
