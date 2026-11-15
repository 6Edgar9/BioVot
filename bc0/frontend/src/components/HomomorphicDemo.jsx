import React, { useState, useEffect } from 'react';
import { setupPaillierKeys, encryptVote, decryptVote, homomorphicAdd } from '../utils/cryptoUtils';
import { Cpu, Plus, Equal, Lock, Unlock, Sparkles, RefreshCw, Layers } from 'lucide-react';

export default function HomomorphicDemo() {
  const [keys, setKeys] = useState(null);
  const [keyBitLength, setKeyBitLength] = useState(512);
  const [generatingKeys, setGeneratingKeys] = useState(false);

  const [vote1, setVote1] = useState(1);
  const [vote2, setVote2] = useState(2);

  const [cipher1, setCipher1] = useState('');
  const [cipher2, setCipher2] = useState('');
  const [cipherSum, setCipherSum] = useState('');
  const [decryptedSum, setDecryptedSum] = useState(null);

  useEffect(() => {
    const loadDefault = async () => {
      const k = await setupPaillierKeys(false);
      setKeys(k);
    };
    loadDefault();
  }, []);

  const handleGenerateFreshKeys = async () => {
    setGeneratingKeys(true);
    try {
      const k = await setupPaillierKeys(true);
      setKeys(k);
      setCipher1('');
      setCipher2('');
      setCipherSum('');
      setDecryptedSum(null);
    } catch (err) {
      console.error("Error generating Paillier keys:", err);
    } finally {
      setGeneratingKeys(false);
    }
  };

  const handleRunDemo = () => {
    if (!keys) return;

    // 1. Cifrar m1 y m2
    const c1 = encryptVote(vote1, keys.publicKey);
    const c2 = encryptVote(vote2, keys.publicKey);

    // 2. Suma homomórfica (multiplicación modular de ciphertexts):
    // E(m1) * E(m2) mod n^2 = E(m1 + m2)
    const cSum = homomorphicAdd(c1, c2, keys.publicKey);

    // 3. Descifrar la suma agregada
    const result = decryptVote(cSum, keys.privateKey);

    setCipher1(c1);
    setCipher2(c2);
    setCipherSum(cSum);
    setDecryptedSum(result);
  };

  useEffect(() => {
    if (keys) {
      handleRunDemo();
    }
  }, [vote1, vote2, keys]);

  return (
    <div style={{ maxWidth: '1080px', margin: '0 auto', padding: '32px 16px' }}>
      {/* Title */}
      <div style={{ textAlign: 'center', marginBottom: '32px' }}>
        <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px', marginBottom: '8px' }}>
          <span className="badge badge-cyan">Pantalla 4</span>
          <span className="badge badge-emerald">Fundamento de Tesis</span>
        </div>
        <h2 style={{ fontSize: '2rem', fontWeight: 800, color: '#f8fafc', letterSpacing: '-0.02em' }}>
          Laboratorio Criptográfico: Aditividad Homomórfica
        </h2>
        <p style={{ color: 'var(--text-secondary)', maxWidth: '700px', margin: '8px auto 0' }}>
          Demostración interactiva del criptosistema de Paillier. La propiedad aditiva permite sumar votos
          cifrados en el ledger sin revelar el contenido de cada papeleta individual.
        </p>
      </div>

      {/* Key Management Bar */}
      <div className="glass-panel" style={{ padding: '20px 24px', marginBottom: '28px', display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '16px' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
          <Cpu size={22} color="var(--accent-cyan)" />
          <div>
            <h4 style={{ fontSize: '1rem', fontWeight: 700, color: '#f8fafc' }}>
              Estado del Par de Claves Paillier (BigInt)
            </h4>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)' }}>
              {keys?.isDefault ? 'Clave de Autoridad Electoral (Precalculada 512-bit)' : 'Clave generada en vivo por el navegador'}
            </span>
          </div>
        </div>

        <button
          onClick={handleGenerateFreshKeys}
          disabled={generatingKeys}
          className="btn btn-secondary"
          style={{ fontSize: '0.85rem', padding: '10px 16px' }}
        >
          {generatingKeys ? (
            <>
              <RefreshCw size={14} className="animate-spin" /> Generando primos de 512 bits...
            </>
          ) : (
            <>
              <Sparkles size={14} color="var(--accent-cyan)" /> Generar Nuevo Par en Navegador
            </>
          )}
        </button>
      </div>

      {/* Interactive Inputs */}
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(320px, 1fr))', gap: '24px', marginBottom: '28px' }}>
        {/* Vote 1 */}
        <div className="glass-panel" style={{ padding: '24px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '16px' }}>
            <span className="badge badge-cyan">Voto A</span>
            <Lock size={18} color="var(--accent-cyan)" />
          </div>
          <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '8px' }}>
            Valor del Voto 1 (Plaintext m₁):
          </label>
          <input
            type="number"
            value={vote1}
            onChange={(e) => setVote1(Number(e.target.value))}
            className="input-field"
            style={{ fontSize: '1.2rem', fontWeight: 700, textAlign: 'center', marginBottom: '14px' }}
          />
          <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', display: 'block', marginBottom: '4px' }}>
            Ciphertext c₁ = E(m₁):
          </span>
          <div className="hash-pill" style={{ maxHeight: '60px', overflowY: 'auto' }}>
            {cipher1 || 'Calculando...'}
          </div>
        </div>

        {/* Vote 2 */}
        <div className="glass-panel" style={{ padding: '24px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '16px' }}>
            <span className="badge badge-emerald">Voto B</span>
            <Lock size={18} color="var(--accent-emerald)" />
          </div>
          <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '8px' }}>
            Valor del Voto 2 (Plaintext m₂):
          </label>
          <input
            type="number"
            value={vote2}
            onChange={(e) => setVote2(Number(e.target.value))}
            className="input-field"
            style={{ fontSize: '1.2rem', fontWeight: 700, textAlign: 'center', marginBottom: '14px' }}
          />
          <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', display: 'block', marginBottom: '4px' }}>
            Ciphertext c₂ = E(m₂):
          </span>
          <div className="hash-pill" style={{ maxHeight: '60px', overflowY: 'auto' }}>
            {cipher2 || 'Calculando...'}
          </div>
        </div>
      </div>

      {/* Homomorphic Operation Box */}
      <div className="glass-panel" style={{ padding: '32px', border: '1px solid var(--accent-cyan)', boxShadow: 'var(--shadow-glow-cyan)' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px', marginBottom: '20px' }}>
          <Layers size={24} color="var(--accent-cyan)" />
          <h3 style={{ fontSize: '1.3rem', fontWeight: 800, color: '#f8fafc' }}>
            Multiplicación Modular en Espacio Cifrado (Suma Homomórfica)
          </h3>
        </div>

        <div style={{
          background: 'rgba(10, 16, 30, 0.9)',
          padding: '20px',
          borderRadius: 'var(--radius-md)',
          fontFamily: 'var(--font-mono)',
          fontSize: '0.95rem',
          color: '#38bdf8',
          marginBottom: '20px',
          overflowX: 'auto',
          border: '1px solid var(--border-subtle)'
        }}>
          c_total = (c₁ · c₂) mod n²
        </div>

        <div style={{ marginBottom: '20px' }}>
          <span style={{ fontSize: '0.8rem', color: 'var(--text-muted)', display: 'block', marginBottom: '6px' }}>
            Ciphertext Agregado Resultante (c_total):
          </span>
          <div className="hash-pill" style={{ maxHeight: '80px', overflowY: 'auto', color: '#c084fc' }}>
            {cipherSum || 'Calculando adición homomórfica...'}
          </div>
        </div>

        {/* Decryption Verification */}
        <div style={{
          padding: '20px',
          background: 'rgba(16, 185, 129, 0.1)',
          border: '1px solid rgba(16, 185, 129, 0.3)',
          borderRadius: 'var(--radius-md)',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '16px'
        }}>
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', color: '#34d399', fontWeight: 700, marginBottom: '4px' }}>
              <Unlock size={18} /> Descifrado con Clave Privada de la Autoridad (D(c_total)):
            </div>
            <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
              El resultado coincide exactamente con m₁ + m₂ ({vote1} + {vote2} = {vote1 + vote2}) sin haber descifrado jamás los votos individuales.
            </p>
          </div>

          <div style={{
            fontSize: '2.2rem',
            fontWeight: 800,
            fontFamily: 'var(--font-mono)',
            color: '#34d399',
            background: 'rgba(15, 23, 42, 0.8)',
            padding: '8px 24px',
            borderRadius: 'var(--radius-md)',
            border: '1px solid rgba(16, 185, 129, 0.5)'
          }}>
            {decryptedSum !== null ? decryptedSum : '...'}
          </div>
        </div>
      </div>
    </div>
  );
}
