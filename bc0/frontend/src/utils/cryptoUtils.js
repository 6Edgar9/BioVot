import * as paillier from 'paillier-bigint';

/**
 * Utilitario para cálculo de hash SHA-256 local y determinista usando Web Cryptography API nativa.
 * Garantiza cero dependencias pesadas y máxima velocidad en el navegador.
 */
export async function sha256(message) {
  const encoder = new TextEncoder();
  const data = encoder.encode(message);
  const cryptoObj = globalThis.crypto || (typeof window !== 'undefined' ? window.crypto : null);
  const hashBuffer = await cryptoObj.subtle.digest('SHA-256', data);
  const hashArray = Array.from(new Uint8Array(hashBuffer));
  return hashArray.map(b => b.toString(16).padStart(2, '0')).join('');
}

/**
 * Genera un Nullifier determinista para el elector en una elección dada.
 * Nullifier = SHA-256(voterKey + ":" + electionId)
 * Esto previene el doble voto sin revelar la identidad del elector en el ledger.
 */
export async function generateNullifier(voterKey, electionId = 'ELECTION_2026_PRESIDENCIAL') {
  if (!voterKey) throw new Error('Se requiere voterKey para generar el nullifier');
  return await sha256(`NULLIFIER:${voterKey}:${electionId}`);
}

/**
 * Genera un compromiso criptográfico SHA-256 para validación de consistencia.
 * Proof = SHA-256(candidateIndex + ":" + voterSecret)
 */
export async function generateProof(candidateIndex, voterSecret) {
  return await sha256(`PROOF_COMMITMENT:${candidateIndex}:${voterSecret}`);
}

// Par de claves Paillier predeterminado de 512 bits para la Autoridad Electoral (JNE/ONPE)
// Permite que la aplicación arranque instantáneamente sin esperar cálculo intensivo de primos,
// y mantiene la capacidad de sumar homomórficamente todos los votos cifrados con la misma clave.
const DEFAULT_ELECTION_KEYPAIR = {
  publicKey: {
    n: "11414407261606570437919640405189184078765008383769683476493570563790357055967773517146612400307085018119402424907328643048552902498862661328494702613228013",
    g: "59591111292262358365878473858455384378943956932348031000018130655622707570042830647668306399866751419492063684263439467643268394964178601614002507874928443360471277270973664849665197664718073659329878749660335278469754895148251588046058550320043835134747707766814285240591053692946551598136607536860042791709"
  },
  privateKey: {
    lambda: "2853601815401642609479910101297296019691252095942420869123392640947589263991889522568332863366551079347304833840833100106532034941499786569545988928859432",
    mu: "9294139528623894601608338949004834985171656652519701265531461556515492309482140658811197669829901947608466469689131638223203455642586146522110839117678172",
    _p: "121416617705274087259717970352958853174591954677271281407953943094124933022437",
    _q: "94010255575672753620982759830130690821650667747491451455561107216621964767849"
  }
};

/**
 * Configura o genera el par de claves Paillier.
 * @param {boolean} generateNew - Si es true, genera un nuevo par de 512 bits usando paillier-bigint
 * @returns {Promise<{ publicKey: paillier.PublicKey, privateKey: paillier.PrivateKey, isDefault: boolean }>}
 */
export async function setupPaillierKeys(generateNew = false) {
  if (generateNew) {
    // Generar claves frescas de 512 bits en el cliente
    const keyPair = await paillier.generateRandomKeys(512);
    return {
      publicKey: keyPair.publicKey,
      privateKey: keyPair.privateKey,
      isDefault: false
    };
  }

  // Reconstruir instancias PublicKey y PrivateKey a partir de parámetros serializados
  const pub = new paillier.PublicKey(
    BigInt(DEFAULT_ELECTION_KEYPAIR.publicKey.n),
    BigInt(DEFAULT_ELECTION_KEYPAIR.publicKey.g)
  );
  const priv = new paillier.PrivateKey(
    BigInt(DEFAULT_ELECTION_KEYPAIR.privateKey.lambda),
    BigInt(DEFAULT_ELECTION_KEYPAIR.privateKey.mu),
    pub,
    BigInt(DEFAULT_ELECTION_KEYPAIR.privateKey._p),
    BigInt(DEFAULT_ELECTION_KEYPAIR.privateKey._q)
  );

  return {
    publicKey: pub,
    privateKey: priv,
    isDefault: true
  };
}

/**
 * Cifra homomórficamente la opción elegida utilizando la clave pública Paillier.
 * c = g^m * r^n mod n^2
 * @param {number|bigint} candidateIndex - Índice numérico del candidato (ej. 1, 2, 3)
 * @param {paillier.PublicKey} publicKey - Clave pública Paillier
 * @returns {string} - Cadena decimal del ciphertext resultante (BigInt serializado)
 */
export function encryptVote(candidateIndex, publicKey) {
  if (!publicKey || !(publicKey instanceof paillier.PublicKey)) {
    throw new Error('Instancia válida de PublicKey requerida para cifrar');
  }
  const plaintext = BigInt(candidateIndex);
  const ciphertext = publicKey.encrypt(plaintext);
  return ciphertext.toString(10);
}

/**
 * Descifra un ciphertext utilizando la clave privada Paillier (para propósitos de auditoría/demostración).
 * @param {string|bigint} ciphertextStr - Cadena o BigInt cifrado
 * @param {paillier.PrivateKey} privateKey - Clave privada Paillier
 * @returns {number} - Valor entero original descifrado
 */
export function decryptVote(ciphertextStr, privateKey) {
  if (!privateKey || !(privateKey instanceof paillier.PrivateKey)) {
    throw new Error('Instancia válida de PrivateKey requerida para descifrar');
  }
  const c = BigInt(ciphertextStr);
  const plaintext = privateKey.decrypt(c);
  return Number(plaintext);
}

/**
 * Suma homomórficamente dos votos cifrados sin descifrarlos:
 * E(m1) * E(m2) mod n^2 = E(m1 + m2)
 */
export function homomorphicAdd(ciphertextA, ciphertextB, publicKey) {
  const cA = BigInt(ciphertextA);
  const cB = BigInt(ciphertextB);
  const cSum = publicKey.addition(cA, cB);
  return cSum.toString(10);
}
