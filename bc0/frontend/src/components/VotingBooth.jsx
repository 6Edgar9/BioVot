import React, { useState, useEffect } from 'react';
import axios from 'axios';
import { 
  generateNullifier, 
  encryptVote, 
  generateProof, 
  setupPaillierKeys 
} from '../utils/cryptoUtils';
import { 
  Vote, 
  Lock, 
  ShieldCheck, 
  Send, 
  AlertOctagon, 
  CheckCircle2, 
  RefreshCw, 
  Key, 
  Layers, 
  Eye, 
  EyeOff 
} from 'lucide-react';

const CANDIDATES = [
  {
    index: 1,
    title: 'Lista A: Alianza Digital & Innovación',
    slogan: 'Transformación tecnológica con transparencia total',
    color: '#06b6d4',
    badge: 'Opción 1'
  },
  {
    index: 2,
    title: 'Lista B: Renovación Institucional',
    slogan: 'Integridad democrática y gobernanza verificable',
    color: '#8b5cf6',
    badge: 'Opción 2'
  },
  {
    index: 3,
    title: 'Voto en Blanco / Nulo',
    slogan: 'Expresión formal de no preferencia',
    color: '#64748b',
    badge: 'Opción 3'
  }
];

export default function VotingBooth({ 
  backendUrl, 
  voterSecret, 
  setVoterSecret, 
  onVoteSuccess 
}) {
  const [selectedCandidate, setSelectedCandidate] = useState(1);
  const [electionId, setElectionId] = useState('ELECTION_2026_PRESIDENCIAL');
  const [paillierKeys, setPaillierKeys] = useState(null);
  const [keysLoading, setKeysLoading] = useState(true);

  // Estados criptográficos calculados localmente
  const [localCrypto, setLocalCrypto] = useState({
    nullifier: '',
    encryptedVote: '',
    proofData: '',
    computing: false
  });

  const [submitting, setSubmitting] = useState(false);
  const [conflictError, setConflictError] = useState(null);
  const [generalError, setGeneralError] = useState(null);
  const [showFullCiphertext, setShowFullCiphertext] = useState(false);

  // Inicializar claves Paillier en el navegador
  useEffect(() => {
    const initKeys = async () => {
      setKeysLoading(true);
      try {
        const keys = await setupPaillierKeys(false); // Carga claves de la Autoridad Electoral
        setPaillierKeys(keys);
      } catch (err) {
        console.error("Error setting up Paillier keys:", err);
      } finally {
        setKeysLoading(false);
      }
    };
    initKeys();
  }, []);

  // Calcular criptografía en cliente cuando cambia la opción o la clave del votante
  useEffect(() => {
    const computeVoteCrypto = async () => {
      if (!paillierKeys || !voterSecret) return;

      setLocalCrypto(prev => ({ ...prev, computing: true }));
      try {
        const nullifier = await generateNullifier(voterSecret, electionId);
        const encryptedVote = encryptVote(selectedCandidate, paillierKeys.publicKey);
        const proofData = await generateProof(selectedCandidate, voterSecret);

        setLocalCrypto({
          nullifier,
          encryptedVote,
          proofData,
          computing: false
        });
        setConflictError(null);
        setGeneralError(null);
      } catch (err) {
        console.error("Error encrypting vote client-side:", err);
        setLocalCrypto(prev => ({ ...prev, computing: false }));
      }
    };

    computeVoteCrypto();
  }, [selectedCandidate, voterSecret, electionId, paillierKeys]);

  const handleCastVote = async () => {
    if (!localCrypto.nullifier || !localCrypto.encryptedVote) return;
    setSubmitting(true);
    setConflictError(null);
    setGeneralError(null);

    try {
      const payload = {
        nullifier: localCrypto.nullifier,
        encryptedVote: localCrypto.encryptedVote,
        proofData: localCrypto.proofData
      };

      const res = await axios.post(`${backendUrl}/api/vote`, payload);

      if (res.status === 201 && res.data.success) {
        // Notificar éxito al contenedor principal con datos del recibo
        onVoteSuccess({
          txId: res.data.txId,
          nullifier: localCrypto.nullifier,
          encryptedVote: localCrypto.encryptedVote,
          proofData: localCrypto.proofData,
          candidateIndex: selectedCandidate,
          timestamp: new Date().toISOString()
        });
      }
    } catch (error) {
      if (error.response && error.response.status === 409) {
        setConflictError({
          title: '¡ALERTA DE DOBLE VOTO DETECTADO! (HTTP 409 Conflict)',
          message: error.response.data.error || 'El voto ya ha sido emitido con este nullifier en Hyperledger Fabric.',
          nullifier: localCrypto.nullifier
        });
      } else {
        setGeneralError(
          error.response?.data?.error || error.message || 'Error al emitir voto en la red Fabric'
        );
      }
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div style={{ maxWidth: '1080px', margin: '0 auto', padding: '32px 16px' }}>
      {/* Header */}
      <div style={{ textAlign: 'center', marginBottom: '32px' }}>
        <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px', marginBottom: '8px' }}>
          <span className="badge badge-cyan">Pantalla 2</span>
          <span className="badge badge-emerald">Cifrado Homomórfico Paillier</span>
        </div>
        <h2 style={{ fontSize: '2rem', fontWeight: 800, color: '#f8fafc', letterSpacing: '-0.02em' }}>
          Cabina de Votación & Cédula Digital
        </h2>
        <p style={{ color: 'var(--text-secondary)', maxWidth: '680px', margin: '8px auto 0' }}>
          Seleccione su opción de voto. El cifrado homomórfico y el cálculo del Nullifier se ejecutan
          estrictamente en su navegador antes de transmitir la transacción al Gateway de Fabric.
        </p>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(420px, 1fr))', gap: '28px' }}>
        {/* Columna Izquierda: Cédula de Votación */}
        <div className="glass-panel" style={{ padding: '28px' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '20px' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
              <Vote size={22} color="var(--accent-cyan)" />
              <h3 style={{ fontSize: '1.2rem', fontWeight: 700 }}>Cédula de Sufragio Oficial</h3>
            </div>
            <span className="badge badge-cyan" style={{ fontSize: '0.7rem' }}>
              ID: {electionId}
            </span>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: '14px', marginBottom: '24px' }}>
            {CANDIDATES.map((cand) => {
              const isSelected = selectedCandidate === cand.index;
              return (
                <div
                  key={cand.index}
                  id={`candidate-card-${cand.index}`}
                  onClick={() => setSelectedCandidate(cand.index)}
                  style={{
                    padding: '18px 20px',
                    borderRadius: 'var(--radius-md)',
                    background: isSelected ? 'rgba(6, 182, 212, 0.12)' : 'rgba(15, 23, 42, 0.6)',
                    border: `2px solid ${isSelected ? cand.color : 'var(--border-subtle)'}`,
                    cursor: 'pointer',
                    transition: 'all 0.2s cubic-bezier(0.4, 0, 0.2, 1)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    boxShadow: isSelected ? `0 0 18px ${cand.color}33` : 'none'
                  }}
                >
                  <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
                    <div style={{
                      width: '28px',
                      height: '28px',
                      borderRadius: '50%',
                      border: `2px solid ${isSelected ? cand.color : 'var(--text-muted)'}`,
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      background: isSelected ? cand.color : 'transparent'
                    }}>
                      {isSelected && <div style={{ width: '10px', height: '10px', borderRadius: '50%', background: '#fff' }} />}
                    </div>

                    <div>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                        <span style={{ fontWeight: 700, fontSize: '1rem', color: '#f8fafc' }}>
                          {cand.title}
                        </span>
                        <span className="badge" style={{ background: `${cand.color}22`, color: cand.color }}>
                          {cand.badge}
                        </span>
                      </div>
                      <span style={{ fontSize: '0.8rem', color: 'var(--text-secondary)', display: 'block', marginTop: '2px' }}>
                        {cand.slogan}
                      </span>
                    </div>
                  </div>

                  <div style={{
                    fontFamily: 'var(--font-mono)',
                    fontSize: '1.2rem',
                    fontWeight: 700,
                    color: isSelected ? cand.color : 'var(--text-muted)'
                  }}>
                    m = {cand.index}
                  </div>
                </div>
              );
            })}
          </div>

          {/* Voter Secret Key Mini-controller */}
          <div style={{
            padding: '14px',
            background: 'rgba(10, 16, 30, 0.7)',
            borderRadius: 'var(--radius-sm)',
            border: '1px solid var(--border-subtle)',
            marginBottom: '20px'
          }}>
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '6px' }}>
              <span style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', display: 'flex', alignItems: 'center', gap: '4px' }}>
                <Key size={13} color="var(--accent-cyan)" /> Clave Secreta del Elector (Cliente):
              </span>
              <span className="badge badge-emerald" style={{ fontSize: '0.65rem' }}>Local Storage</span>
            </div>
            <input 
              id="input-voter-secret-booth"
              type="text" 
              value={voterSecret} 
              onChange={(e) => setVoterSecret(e.target.value)}
              className="input-field font-mono"
              style={{ fontSize: '0.8rem', padding: '8px 12px', color: '#38bdf8' }}
              placeholder="Clave secreta del votante..."
            />
          </div>

          {/* Submit Button */}
          <button
            id="btn-cast-vote"
            onClick={handleCastVote}
            disabled={submitting || keysLoading || localCrypto.computing || !voterSecret}
            className="btn btn-emerald"
            style={{ width: '100%', padding: '16px', fontSize: '1.05rem' }}
          >
            {submitting ? (
              <>
                <RefreshCw size={20} className="animate-spin" /> Transmitiendo Voto a Fabric Gateway...
              </>
            ) : (
              <>
                <Send size={20} /> Emitir Voto Cifrado a la Blockchain
              </>
            )}
          </button>

          {/* Conflict Alert (409) */}
          {conflictError && (
            <div 
              id="alert-double-voting"
              style={{
                marginTop: '20px',
                padding: '18px',
                borderRadius: 'var(--radius-md)',
                background: 'rgba(239, 68, 68, 0.15)',
                border: '2px solid rgba(239, 68, 68, 0.7)',
                boxShadow: '0 0 25px rgba(239, 68, 68, 0.25)'
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '8px' }}>
                <AlertOctagon size={24} color="#ef4444" />
                <h4 style={{ color: '#f87171', fontWeight: 800, fontSize: '0.98rem' }}>
                  {conflictError.title}
                </h4>
              </div>
              <p style={{ fontSize: '0.85rem', color: '#fca5a5', lineHeight: 1.4, marginBottom: '10px' }}>
                {conflictError.message}
              </p>
              <div style={{ fontSize: '0.75rem', color: 'var(--text-muted)' }}>
                Nullifier en colisión:
                <div className="hash-pill" style={{ color: '#f87171', borderColor: 'rgba(239, 68, 68, 0.4)', marginTop: '4px' }}>
                  {conflictError.nullifier}
                </div>
              </div>
              <p style={{ fontSize: '0.78rem', color: '#fca5a5', marginTop: '10px', fontStyle: 'italic' }}>
                🛡️ El smart contract <code>VoteCast</code> en Fabric bloqueó la transacción antes de alterar el estado.
              </p>
            </div>
          )}

          {/* General Error */}
          {generalError && (
            <div style={{
              marginTop: '16px',
              padding: '14px',
              borderRadius: 'var(--radius-md)',
              background: 'rgba(244, 63, 94, 0.15)',
              border: '1px solid rgba(244, 63, 94, 0.4)',
              color: '#fb7185',
              fontSize: '0.85rem'
            }}>
              <strong>Error:</strong> {generalError}
            </div>
          )}
        </div>

        {/* Columna Derecha: Pipeline Criptográfico en Vivo */}
        <div className="glass-panel" style={{ padding: '28px', display: 'flex', flexDirection: 'column', justifyContent: 'space-between' }}>
          <div>
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '20px' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                <Lock size={22} color="var(--accent-emerald)" />
                <h3 style={{ fontSize: '1.2rem', fontWeight: 700 }}>Motor Criptográfico en Cliente</h3>
              </div>
              <span className="badge badge-emerald" style={{ fontSize: '0.7rem' }}>
                100% In-Browser
              </span>
            </div>

            <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', marginBottom: '18px' }}>
              Demostración en tiempo real de cómo se procesa su papeleta antes de viajar a la red Fabric:
            </p>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
              {/* Step 1: Nullifier */}
              <div style={{ padding: '14px', background: 'rgba(15, 23, 42, 0.7)', borderRadius: 'var(--radius-md)', border: '1px solid var(--border-subtle)' }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '4px' }}>
                  <span style={{ fontSize: '0.78rem', fontWeight: 600, color: 'var(--text-primary)' }}>
                    Paso 1: Generación de Nullifier Determinista
                  </span>
                  <span style={{ fontSize: '0.7rem', color: 'var(--accent-cyan)' }}>SHA-256</span>
                </div>
                <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)', marginBottom: '6px' }}>
                  H(voterSecret : electionId) previene el doble voto sin revelar quién votó.
                </div>
                <div className="hash-pill" id="display-booth-nullifier">
                  {localCrypto.nullifier || 'Generando...'}
                </div>
              </div>

              {/* Step 2: Paillier Homomorphic Encryption */}
              <div style={{ padding: '14px', background: 'rgba(15, 23, 42, 0.7)', borderRadius: 'var(--radius-md)', border: '1px solid var(--border-subtle)' }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '4px' }}>
                  <span style={{ fontSize: '0.78rem', fontWeight: 600, color: 'var(--text-primary)' }}>
                    Paso 2: Cifrado Homomórfico Paillier (c = g^m · r^n mod n²)
                  </span>
                  <button 
                    onClick={() => setShowFullCiphertext(!showFullCiphertext)}
                    style={{ background: 'none', border: 'none', color: 'var(--accent-cyan)', cursor: 'pointer', fontSize: '0.7rem', display: 'flex', alignItems: 'center', gap: '4px' }}
                  >
                    {showFullCiphertext ? <EyeOff size={12} /> : <Eye size={12} />}
                    {showFullCiphertext ? 'Truncar' : 'Ver Completo'}
                  </button>
                </div>
                <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)', marginBottom: '6px' }}>
                  Voto m={selectedCandidate} cifrado con la clave pública de 512 bits de la Autoridad Electoral.
                </div>
                <div className="hash-pill" id="display-booth-ciphertext" style={{ maxHeight: showFullCiphertext ? '180px' : '65px', overflowY: 'auto' }}>
                  {localCrypto.encryptedVote ? (
                    showFullCiphertext ? localCrypto.encryptedVote : `${localCrypto.encryptedVote.slice(0, 70)}... (${localCrypto.encryptedVote.length} dígitos decimales)`
                  ) : 'Cifrando con paillier-bigint...'}
                </div>
              </div>

              {/* Step 3: Proof Data */}
              <div style={{ padding: '14px', background: 'rgba(15, 23, 42, 0.7)', borderRadius: 'var(--radius-md)', border: '1px solid var(--border-subtle)' }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '4px' }}>
                  <span style={{ fontSize: '0.78rem', fontWeight: 600, color: 'var(--text-primary)' }}>
                    Paso 3: Compromiso de Prueba Criptográfica
                  </span>
                  <span style={{ fontSize: '0.7rem', color: '#a855f7' }}>Commitment</span>
                </div>
                <div style={{ fontSize: '0.72rem', color: 'var(--text-muted)', marginBottom: '6px' }}>
                  H(candidateIndex : voterSecret) garantiza consistencia del elector.
                </div>
                <div className="hash-pill" id="display-booth-proofdata">
                  {localCrypto.proofData || 'Generando compromiso...'}
                </div>
              </div>
            </div>
          </div>

          {/* Privacy Guarantee Footer */}
          <div style={{
            marginTop: '20px',
            padding: '14px',
            background: 'rgba(6, 182, 212, 0.08)',
            border: '1px solid rgba(6, 182, 212, 0.25)',
            borderRadius: 'var(--radius-md)',
            fontSize: '0.78rem',
            color: '#bae6fd'
          }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontWeight: 700, marginBottom: '4px', color: '#38bdf8' }}>
              <ShieldCheck size={16} /> Garantía de Anonimato Estricto
            </div>
            El payload enviado a la API contiene únicamente <code>{'{ nullifier, encryptedVote, proofData }'}</code>. 
            El DNI, nombre, IP y clave privada nunca salen de la memoria RAM del cliente.
          </div>
        </div>
      </div>
    </div>
  );
}
