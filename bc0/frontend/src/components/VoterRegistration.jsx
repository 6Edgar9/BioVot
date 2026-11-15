import React, { useState, useEffect } from 'react';
import axios from 'axios';
import { sha256 } from '../utils/cryptoUtils';
import { UserCheck, Key, Fingerprint, Shield, ArrowRight, AlertTriangle, CheckCircle, RefreshCw } from 'lucide-react';

export default function VoterRegistration({ 
  backendUrl, 
  voterSecret, 
  setVoterSecret, 
  onNavigateToBooth 
}) {
  const [dni, setDni] = useState('74829103');
  const [biometricTemplate, setBiometricTemplate] = useState('BIO_TEMPLATE_MINUTIAE_FINGER_R1_X49Y28');
  const [computedCrypto, setComputedCrypto] = useState({
    voterIdHash: '',
    biometricHash: '',
    proofData: ''
  });
  const [loading, setLoading] = useState(false);
  const [statusMessage, setStatusMessage] = useState(null);

  // Genera un secreto criptográfico aleatorio en el cliente si aún no existe
  const generateNewSecret = () => {
    const array = new Uint8Array(16);
    window.crypto.getRandomValues(array);
    const secret = Array.from(array, b => b.toString(16).padStart(2, '0')).join('');
    setVoterSecret(secret);
  };

  useEffect(() => {
    if (!voterSecret) {
      generateNewSecret();
    }
  }, []);

  // Recalcular hashes criptográficos en el cliente ante cualquier cambio de DNI o secreto
  useEffect(() => {
    const computeHashes = async () => {
      if (!dni) return;
      try {
        const idHash = await sha256(`VOTER_DNI:${dni}`);
        const bioHash = await sha256(`BIOMETRIC_DATA:${biometricTemplate}`);
        const secret = voterSecret || 'SECRET_MOCK';
        const proof = await sha256(`ELIGIBILITY_PROOF:${idHash}:${secret}`);

        setComputedCrypto({
          voterIdHash: idHash,
          biometricHash: bioHash,
          proofData: proof
        });
      } catch (err) {
        console.error("Error computing client-side hashes:", err);
      }
    };
    computeHashes();
  }, [dni, biometricTemplate, voterSecret]);

  const handleRegister = async (e) => {
    e.preventDefault();
    setLoading(true);
    setStatusMessage(null);

    try {
      const payload = {
        voterIdHash: computedCrypto.voterIdHash,
        biometricHash: computedCrypto.biometricHash,
        proofData: computedCrypto.proofData
      };

      const res = await axios.post(`${backendUrl}/api/voter/register`, payload);
      
      if (res.status === 201) {
        setStatusMessage({
          type: 'success',
          title: '¡Votante Registrado Exitosamente!',
          message: 'El hash de identidad y elegibilidad ha sido persistido en el World State de Hyperledger Fabric bajo la autoridad OrgJNE/OrgONPE.'
        });
      }
    } catch (error) {
      if (error.response && error.response.status === 409) {
        setStatusMessage({
          type: 'conflict',
          title: 'Votante Ya Registrado (HTTP 409)',
          message: 'El voterIdHash ya se encuentra en el padrón electoral de la blockchain. No se permiten registros duplicados.'
        });
      } else {
        setStatusMessage({
          type: 'error',
          title: 'Error de Comunicación',
          message: error.response?.data?.error || error.message
        });
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div style={{ maxWidth: '960px', margin: '0 auto', padding: '32px 16px' }}>
      {/* Title Header */}
      <div style={{ textAlign: 'center', marginBottom: '32px' }}>
        <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px', marginBottom: '8px' }}>
          <span className="badge badge-cyan">Pantalla 1</span>
          <span className="badge badge-emerald">Validación Criptográfica</span>
        </div>
        <h2 style={{ fontSize: '2rem', fontWeight: 800, color: '#f8fafc', letterSpacing: '-0.02em' }}>
          Padrón Electoral & Registro de Votante
        </h2>
        <p style={{ color: 'var(--text-secondary)', maxWidth: '640px', margin: '8px auto 0' }}>
          Simulación del registro presencial/biométrico previo. Los datos sensibles (DNI y biometría) 
          se procesan exclusivamente como hashes unidireccionales en el ledger.
        </p>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(360px, 1fr))', gap: '24px' }}>
        {/* Form Column */}
        <div className="glass-panel" style={{ padding: '28px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '20px' }}>
            <UserCheck size={22} color="var(--accent-cyan)" />
            <h3 style={{ fontSize: '1.2rem', fontWeight: 700 }}>Credenciales del Elector</h3>
          </div>

          <form onSubmit={handleRegister}>
            {/* DNI Input */}
            <div style={{ marginBottom: '18px' }}>
              <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '8px' }}>
                Documento Nacional de Identidad (DNI)
              </label>
              <input 
                id="input-dni"
                type="text" 
                value={dni} 
                onChange={(e) => setDni(e.target.value)}
                placeholder="Ej. 74829103" 
                className="input-field" 
                required
              />
              <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', display: 'block', marginTop: '4px' }}>
                Modifique el DNI para simular diferentes votantes.
              </span>
            </div>

            {/* Biometric Simulation Input */}
            <div style={{ marginBottom: '18px' }}>
              <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '8px' }}>
                Plantilla Biométrica Simulada (Template Minutiae)
              </label>
              <div style={{ display: 'flex', gap: '8px' }}>
                <input 
                  id="input-biometric"
                  type="text" 
                  value={biometricTemplate} 
                  onChange={(e) => setBiometricTemplate(e.target.value)}
                  className="input-field font-mono" 
                  style={{ fontSize: '0.8rem' }}
                />
              </div>
            </div>

            {/* Voter Secret Key */}
            <div style={{ marginBottom: '24px' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
                <label style={{ fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)' }}>
                  Clave Secreta del Votante (Solo en Cliente)
                </label>
                <button
                  type="button"
                  onClick={generateNewSecret}
                  className="btn-secondary"
                  style={{ padding: '4px 10px', fontSize: '0.75rem', borderRadius: '6px' }}
                >
                  <RefreshCw size={12} /> Regenerar
                </button>
              </div>
              <input 
                id="input-secret"
                type="text" 
                value={voterSecret} 
                onChange={(e) => setVoterSecret(e.target.value)}
                className="input-field font-mono" 
                style={{ fontSize: '0.85rem', color: '#38bdf8' }}
              />
              <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', display: 'block', marginTop: '4px' }}>
                Esta clave NUNCA viaja al backend ni a la blockchain. Se almacena localmente para emitir el voto anónimo.
              </span>
            </div>

            <button 
              id="btn-register-voter"
              type="submit" 
              disabled={loading || !dni}
              className="btn btn-primary"
              style={{ width: '100%', padding: '14px' }}
            >
              {loading ? (
                <>
                  <RefreshCw size={18} className="animate-spin" /> Registrando en Hyperledger Fabric...
                </>
              ) : (
                <>
                  <Shield size={18} /> Registrar en Padrón (POST /api/voter/register)
                </>
              )}
            </button>
          </form>

          {/* Status Message Alerts */}
          {statusMessage && (
            <div style={{
              marginTop: '20px',
              padding: '16px',
              borderRadius: 'var(--radius-md)',
              background: statusMessage.type === 'success' 
                ? 'rgba(16, 185, 129, 0.1)' 
                : statusMessage.type === 'conflict' 
                  ? 'rgba(245, 158, 11, 0.12)' 
                  : 'rgba(239, 68, 68, 0.12)',
              border: `1px solid ${
                statusMessage.type === 'success' ? 'rgba(16, 185, 129, 0.4)' : 
                statusMessage.type === 'conflict' ? 'rgba(245, 158, 11, 0.4)' : 'rgba(239, 68, 68, 0.4)'
              }`
            }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '6px' }}>
                {statusMessage.type === 'success' ? (
                  <CheckCircle size={18} color="#10b981" />
                ) : (
                  <AlertTriangle size={18} color={statusMessage.type === 'conflict' ? '#f59e0b' : '#ef4444'} />
                )}
                <span style={{ 
                  fontWeight: 700, 
                  fontSize: '0.9rem',
                  color: statusMessage.type === 'success' ? '#34d399' : statusMessage.type === 'conflict' ? '#fbbf24' : '#f87171'
                }}>
                  {statusMessage.title}
                </span>
              </div>
              <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)' }}>
                {statusMessage.message}
              </p>

              {statusMessage.type === 'success' && (
                <button
                  id="btn-goto-booth"
                  onClick={onNavigateToBooth}
                  className="btn btn-emerald"
                  style={{ marginTop: '14px', width: '100%', fontSize: '0.88rem', padding: '10px' }}
                >
                  Continuar a la Cabina de Votación <ArrowRight size={16} />
                </button>
              )}
            </div>
          )}
        </div>

        {/* Cryptographic Inspector Column */}
        <div className="glass-panel" style={{ padding: '28px', display: 'flex', flexDirection: 'column', justifyContent: 'space-between' }}>
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '20px' }}>
              <Fingerprint size={22} color="var(--accent-emerald)" />
              <h3 style={{ fontSize: '1.2rem', fontWeight: 700 }}>Hashes Generados en Cliente</h3>
            </div>

            <p style={{ fontSize: '0.82rem', color: 'var(--text-secondary)', marginBottom: '16px' }}>
              Los siguientes valores se calculan en tiempo real usando <code className="font-mono">window.crypto.subtle</code> antes de cualquier llamada de red:
            </p>

            <div style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
              <div>
                <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)', display: 'block', marginBottom: '4px' }}>
                  1. voterIdHash = SHA256(DNI)
                </span>
                <div className="hash-pill" id="display-voteridhash">
                  {computedCrypto.voterIdHash || 'Calculando...'}
                </div>
              </div>

              <div>
                <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)', display: 'block', marginBottom: '4px' }}>
                  2. biometricHash = SHA256(Minutiae)
                </span>
                <div className="hash-pill" id="display-biometrichash">
                  {computedCrypto.biometricHash || 'Calculando...'}
                </div>
              </div>

              <div>
                <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)', display: 'block', marginBottom: '4px' }}>
                  3. proofData = SHA256(voterIdHash : secret)
                </span>
                <div className="hash-pill" id="display-proofdata">
                  {computedCrypto.proofData || 'Calculando...'}
                </div>
              </div>
            </div>
          </div>

          <div style={{
            marginTop: '24px',
            padding: '16px',
            background: 'rgba(15, 23, 42, 0.6)',
            borderRadius: 'var(--radius-md)',
            border: '1px solid var(--border-subtle)',
            fontSize: '0.8rem',
            color: 'var(--text-secondary)'
          }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '6px', color: '#38bdf8', marginBottom: '4px', fontWeight: 600 }}>
              <Key size={14} /> Principio de Privacidad
            </div>
            En el Smart Contract <code className="font-mono">VoterRegistry</code>, este registro valida la elegibilidad del ciudadano sin relacionarlo con ninguna papeleta de votación futura.
          </div>
        </div>
      </div>
    </div>
  );
}
