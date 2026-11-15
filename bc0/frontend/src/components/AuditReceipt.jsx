import React, { useState, useEffect } from 'react';
import axios from 'axios';
import { 
  FileCheck2, 
  Search, 
  Database, 
  Clock, 
  CheckCircle, 
  ExternalLink, 
  Copy, 
  AlertCircle, 
  ShieldCheck, 
  RefreshCw,
  QrCode
} from 'lucide-react';

export default function AuditReceipt({ 
  backendUrl, 
  receiptData, 
  onBackToBooth 
}) {
  const [auditNullifier, setAuditNullifier] = useState(receiptData?.nullifier || '');
  const [ledgerVoteRecord, setLedgerVoteRecord] = useState(null);
  const [loadingAudit, setLoadingAudit] = useState(false);
  const [auditError, setAuditError] = useState(null);
  const [copiedField, setCopiedField] = useState(null);

  // Si viene con un recibo recién emitido, auditar automáticamente en el ledger
  useEffect(() => {
    if (receiptData?.nullifier) {
      setAuditNullifier(receiptData.nullifier);
      fetchLedgerVote(receiptData.nullifier);
    }
  }, [receiptData]);

  const fetchLedgerVote = async (targetNullifier) => {
    const nullifierToQuery = targetNullifier || auditNullifier;
    if (!nullifierToQuery) return;

    setLoadingAudit(true);
    setAuditError(null);
    try {
      const res = await axios.get(`${backendUrl}/api/vote/${nullifierToQuery}`);
      // El backend devuelve el registro guardado por VoteCast
      // Si viene serializado como string o como objeto JSON:
      let data = res.data;
      if (typeof data === 'string') {
        try {
          data = JSON.parse(data);
        } catch (e) {
          // keep as string
        }
      }
      setLedgerVoteRecord(data);
    } catch (err) {
      console.error("Error fetching vote from ledger:", err);
      if (err.response && err.response.status === 404) {
        setAuditError('No se encontró ningún voto registrado con este Nullifier en el Ledger de Fabric.');
      } else {
        setAuditError(err.response?.data?.error || err.message || 'Error consultando la blockchain');
      }
      setLedgerVoteRecord(null);
    } finally {
      setLoadingAudit(false);
    }
  };

  const copyToClipboard = (text, fieldName) => {
    navigator.clipboard.writeText(text);
    setCopiedField(fieldName);
    setTimeout(() => setCopiedField(null), 2000);
  };

  const formatTimestamp = (timestamp) => {
    if (!timestamp) return 'No disponible';
    let sec = timestamp.seconds;
    if (typeof sec === 'object' && sec.low !== undefined) {
      sec = sec.low;
    }
    const d = new Date(sec * 1000);
    return isNaN(d.getTime()) ? JSON.stringify(timestamp) : d.toLocaleString('es-PE', { timeZoneName: 'short' });
  };

  return (
    <div style={{ maxWidth: '1080px', margin: '0 auto', padding: '32px 16px' }}>
      {/* Title */}
      <div style={{ textAlign: 'center', marginBottom: '32px' }}>
        <div style={{ display: 'inline-flex', alignItems: 'center', gap: '8px', marginBottom: '8px' }}>
          <span className="badge badge-cyan">Pantalla 3</span>
          <span className="badge badge-emerald">Auditoría Cero Confianza</span>
        </div>
        <h2 style={{ fontSize: '2rem', fontWeight: 800, color: '#f8fafc', letterSpacing: '-0.02em' }}>
          Constancia Digital & Auditoría en Ledger
        </h2>
        <p style={{ color: 'var(--text-secondary)', maxWidth: '640px', margin: '8px auto 0' }}>
          Verifique de forma independiente que su voto fue sellado con un Transaction ID real
          en el canal <code className="font-mono">votingchannel</code> de Hyperledger Fabric v2.5.
        </p>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(420px, 1fr))', gap: '28px' }}>
        {/* Recibo Oficial Digital */}
        <div className="glass-panel" style={{ padding: '28px', borderTop: '4px solid var(--accent-emerald)' }}>
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: '20px' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
              <FileCheck2 size={24} color="#10b981" />
              <h3 style={{ fontSize: '1.2rem', fontWeight: 700 }}>Constancia de Emisión de Sufragio</h3>
            </div>
            <span className="badge badge-emerald">Estado: Emitido</span>
          </div>

          {receiptData ? (
            <div style={{ display: 'flex', flexDirection: 'column', gap: '16px' }}>
              {/* TxID Box */}
              <div>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '4px' }}>
                  <span style={{ fontSize: '0.78rem', fontWeight: 600, color: 'var(--text-secondary)' }}>
                    Hyperledger Fabric Transaction ID (Real):
                  </span>
                  <button 
                    onClick={() => copyToClipboard(receiptData.txId, 'txId')}
                    style={{ background: 'none', border: 'none', color: 'var(--accent-cyan)', cursor: 'pointer', fontSize: '0.75rem', display: 'flex', alignItems: 'center', gap: '4px' }}
                  >
                    <Copy size={12} /> {copiedField === 'txId' ? '¡Copiado!' : 'Copiar'}
                  </button>
                </div>
                <div className="hash-pill" id="receipt-txid" style={{ color: '#34d399', fontSize: '0.82rem' }}>
                  {receiptData.txId}
                </div>
              </div>

              {/* Nullifier Box */}
              <div>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '4px' }}>
                  <span style={{ fontSize: '0.78rem', fontWeight: 600, color: 'var(--text-secondary)' }}>
                    Nullifier (Identificador Criptográfico Único):
                  </span>
                  <button 
                    onClick={() => copyToClipboard(receiptData.nullifier, 'nullifier')}
                    style={{ background: 'none', border: 'none', color: 'var(--accent-cyan)', cursor: 'pointer', fontSize: '0.75rem', display: 'flex', alignItems: 'center', gap: '4px' }}
                  >
                    <Copy size={12} /> {copiedField === 'nullifier' ? '¡Copiado!' : 'Copiar'}
                  </button>
                </div>
                <div className="hash-pill" id="receipt-nullifier">
                  {receiptData.nullifier}
                </div>
              </div>

              {/* Encrypted Ballot Preview */}
              <div>
                <span style={{ fontSize: '0.78rem', fontWeight: 600, color: 'var(--text-secondary)', display: 'block', marginBottom: '4px' }}>
                  Voto Cifrado Homomórfico (Paillier BigInt):
                </span>
                <div className="hash-pill" style={{ maxHeight: '80px', overflowY: 'auto' }}>
                  {receiptData.encryptedVote}
                </div>
              </div>

              {/* Metadata row */}
              <div style={{
                display: 'grid',
                gridTemplateColumns: '1fr 1fr',
                gap: '12px',
                padding: '14px',
                background: 'rgba(15, 23, 42, 0.6)',
                borderRadius: 'var(--radius-sm)',
                border: '1px solid var(--border-subtle)',
                fontSize: '0.8rem'
              }}>
                <div>
                  <span style={{ color: 'var(--text-muted)', display: 'block' }}>Canal de Red:</span>
                  <strong style={{ color: '#f8fafc' }}>votingchannel</strong>
                </div>
                <div>
                  <span style={{ color: 'var(--text-muted)', display: 'block' }}>Smart Contract:</span>
                  <strong style={{ color: '#f8fafc' }}>votingcc:VoteCast</strong>
                </div>
              </div>

              <div style={{ display: 'flex', gap: '10px', marginTop: '8px' }}>
                <button
                  id="btn-audit-ledger"
                  onClick={() => fetchLedgerVote(receiptData.nullifier)}
                  disabled={loadingAudit}
                  className="btn btn-primary"
                  style={{ flex: 1, padding: '12px' }}
                >
                  {loadingAudit ? (
                    <>
                      <RefreshCw size={16} className="animate-spin" /> Consultando Ledger...
                    </>
                  ) : (
                    <>
                      <Database size={16} /> Auditar en Ledger (GET /api/vote/:nullifier)
                    </>
                  )}
                </button>
              </div>
            </div>
          ) : (
            <div style={{ textAlign: 'center', padding: '40px 16px', color: 'var(--text-secondary)' }}>
              <FileCheck2 size={48} color="var(--text-muted)" style={{ margin: '0 auto 12px' }} />
              <p style={{ fontSize: '0.95rem', fontWeight: 600, marginBottom: '6px' }}>
                Aún no ha emitido un voto en esta sesión.
              </p>
              <p style={{ fontSize: '0.8rem', color: 'var(--text-muted)', marginBottom: '18px' }}>
                Puede emitir un voto en la Cabina o ingresar manualmente un Nullifier a la derecha para auditar un voto existente.
              </p>
              <button 
                onClick={onBackToBooth}
                className="btn btn-secondary"
                style={{ fontSize: '0.85rem' }}
              >
                Ir a Cabina de Votación
              </button>
            </div>
          )}
        </div>

        {/* Panel de Auditoría en Tiempo Real de la Blockchain */}
        <div className="glass-panel" style={{ padding: '28px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '20px' }}>
            <Database size={24} color="var(--accent-cyan)" />
            <h3 style={{ fontSize: '1.2rem', fontWeight: 700 }}>Inspector de Ledger en Vivo</h3>
          </div>

          {/* Search box for any nullifier */}
          <div style={{ marginBottom: '20px' }}>
            <label style={{ display: 'block', fontSize: '0.85rem', fontWeight: 600, color: 'var(--text-secondary)', marginBottom: '8px' }}>
              Buscar Voto por Nullifier:
            </label>
            <div style={{ display: 'flex', gap: '8px' }}>
              <input
                id="input-audit-search"
                type="text"
                value={auditNullifier}
                onChange={(e) => setAuditNullifier(e.target.value)}
                placeholder="Pegar SHA-256 Nullifier..."
                className="input-field font-mono"
                style={{ fontSize: '0.8rem' }}
              />
              <button
                id="btn-search-nullifier"
                onClick={() => fetchLedgerVote(auditNullifier)}
                disabled={loadingAudit || !auditNullifier}
                className="btn btn-secondary"
                style={{ padding: '8px 16px' }}
              >
                <Search size={16} />
              </button>
            </div>
          </div>

          {/* Ledger Response Viewer */}
          {loadingAudit && (
            <div style={{ textAlign: 'center', padding: '40px 16px' }}>
              <RefreshCw size={32} className="animate-spin" color="var(--accent-cyan)" style={{ margin: '0 auto 12px' }} />
              <p style={{ fontSize: '0.85rem', color: 'var(--text-secondary)' }}>
                Consultando nodo peer de OrgJNE a través de gRPC...
              </p>
            </div>
          )}

          {auditError && (
            <div style={{
              padding: '16px',
              borderRadius: 'var(--radius-md)',
              background: 'rgba(239, 68, 68, 0.12)',
              border: '1px solid rgba(239, 68, 68, 0.4)',
              color: '#f87171',
              fontSize: '0.85rem',
              display: 'flex',
              alignItems: 'center',
              gap: '10px'
            }}>
              <AlertCircle size={20} color="#ef4444" />
              <span>{auditError}</span>
            </div>
          )}

          {ledgerVoteRecord && (
            <div id="ledger-audit-result" style={{ display: 'flex', flexDirection: 'column', gap: '14px' }}>
              <div style={{
                padding: '12px 16px',
                background: 'rgba(16, 185, 129, 0.1)',
                border: '1px solid rgba(16, 185, 129, 0.3)',
                borderRadius: 'var(--radius-sm)',
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                color: '#34d399',
                fontSize: '0.85rem',
                fontWeight: 600
              }}>
                <CheckCircle size={18} /> Voto Verificado en el World State de Hyperledger Fabric
              </div>

              <div>
                <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', display: 'block', marginBottom: '2px' }}>
                  Timestamp de Inclusión en Bloque:
                </span>
                <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.85rem', color: '#f8fafc' }}>
                  <Clock size={14} color="var(--accent-cyan)" />
                  {formatTimestamp(ledgerVoteRecord.timestamp)}
                </div>
              </div>

              <div>
                <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', display: 'block', marginBottom: '2px' }}>
                  TxID Oficial Registrado:
                </span>
                <div className="hash-pill" style={{ color: '#38bdf8' }}>
                  {ledgerVoteRecord.txId}
                </div>
              </div>

              <div>
                <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', display: 'block', marginBottom: '2px' }}>
                  Ciphertext Homomórfico Almacenado:
                </span>
                <div className="hash-pill" style={{ maxHeight: '80px', overflowY: 'auto' }}>
                  {ledgerVoteRecord.encryptedVote}
                </div>
              </div>

              <div>
                <span style={{ fontSize: '0.75rem', color: 'var(--text-muted)', display: 'block', marginBottom: '2px' }}>
                  Proof Commitment:
                </span>
                <div className="hash-pill">
                  {ledgerVoteRecord.proofData}
                </div>
              </div>

              {/* JSON Raw Output Accordion */}
              <details style={{
                background: 'rgba(10, 16, 30, 0.8)',
                border: '1px solid var(--border-subtle)',
                borderRadius: 'var(--radius-sm)',
                padding: '10px 14px',
                fontSize: '0.75rem'
              }}>
                <summary style={{ cursor: 'pointer', color: 'var(--accent-cyan)', fontWeight: 600 }}>
                  Ver Registro JSON Raw del Ledger
                </summary>
                <pre style={{
                  marginTop: '10px',
                  fontFamily: 'var(--font-mono)',
                  color: '#94a3b8',
                  overflowX: 'auto',
                  whiteSpace: 'pre-wrap'
                }}>
                  {JSON.stringify(ledgerVoteRecord, null, 2)}
                </pre>
              </details>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
