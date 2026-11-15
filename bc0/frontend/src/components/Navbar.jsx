import React, { useState, useEffect } from 'react';
import axios from 'axios';
import { ShieldCheck, Database, KeyRound, Radio, Cpu, RefreshCw } from 'lucide-react';

export default function Navbar({ activeTab, setActiveTab, backendUrl }) {
  const [healthStatus, setHealthStatus] = useState({ status: 'CHECKING', channel: '' });
  const [loadingHealth, setLoadingHealth] = useState(false);

  const checkHealth = async () => {
    setLoadingHealth(true);
    try {
      const res = await axios.get(`${backendUrl}/api/health`, { timeout: 3000 });
      if (res.data && res.data.status === 'UP') {
        setHealthStatus({ status: 'UP', channel: res.data.channel || 'votingchannel' });
      } else {
        setHealthStatus({ status: 'DOWN', channel: '' });
      }
    } catch (err) {
      setHealthStatus({ status: 'DOWN', channel: '' });
    } finally {
      setLoadingHealth(false);
    }
  };

  useEffect(() => {
    checkHealth();
    const interval = setInterval(checkHealth, 15000);
    return () => clearInterval(interval);
  }, [backendUrl]);

  return (
    <header style={{
      borderBottom: '1px solid var(--border-subtle)',
      background: 'rgba(10, 15, 29, 0.85)',
      backdropFilter: 'blur(20px)',
      position: 'sticky',
      top: 0,
      zIndex: 50
    }}>
      <div style={{
        maxWidth: '1280px',
        margin: '0 auto',
        padding: '16px 24px',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'space-between',
        flexWrap: 'wrap',
        gap: '16px'
      }}>
        {/* Brand */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
          <div style={{
            width: '42px',
            height: '42px',
            borderRadius: '12px',
            background: 'linear-gradient(135deg, #0284c7 0%, #06b6d4 100%)',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            boxShadow: 'var(--shadow-glow-cyan)'
          }}>
            <ShieldCheck size={24} color="#ffffff" />
          </div>
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
              <h1 style={{ fontSize: '1.25rem', fontWeight: 800, letterSpacing: '-0.02em', color: '#f8fafc' }}>
                VotBio <span style={{ color: 'var(--accent-cyan)' }}>Fabric</span>
              </h1>
              <span className="badge badge-cyan" style={{ fontSize: '0.65rem' }}>v2.5 Raft</span>
            </div>
            <p style={{ fontSize: '0.75rem', color: 'var(--text-secondary)' }}>
              Criptografía Homomórfica Paillier en Cliente & Ledger Distribuido
            </p>
          </div>
        </div>

        {/* Status Indicators */}
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <div style={{
            display: 'flex',
            alignItems: 'center',
            gap: '8px',
            padding: '6px 14px',
            background: 'rgba(15, 23, 42, 0.7)',
            borderRadius: '9999px',
            border: '1px solid var(--border-subtle)',
            fontSize: '0.78rem'
          }}>
            <Radio 
              size={14} 
              color={healthStatus.status === 'UP' ? '#10b981' : '#f43f5e'} 
              className={healthStatus.status === 'UP' ? 'pulse-glow' : ''} 
            />
            <span style={{ color: 'var(--text-secondary)' }}>Gateway:</span>
            <span style={{ 
              fontWeight: 600, 
              color: healthStatus.status === 'UP' ? '#34d399' : '#fb7185' 
            }}>
              {healthStatus.status === 'UP' ? `Conectado (${healthStatus.channel})` : 'Desconectado'}
            </span>
            <button 
              onClick={checkHealth} 
              disabled={loadingHealth}
              title="Refrescar estado de red"
              style={{
                background: 'none',
                border: 'none',
                color: 'var(--text-secondary)',
                cursor: 'pointer',
                display: 'flex',
                alignItems: 'center',
                padding: '2px'
              }}
            >
              <RefreshCw size={12} className={loadingHealth ? 'animate-spin' : ''} />
            </button>
          </div>

          <div style={{
            display: 'flex',
            alignItems: 'center',
            gap: '8px',
            padding: '6px 14px',
            background: 'rgba(15, 23, 42, 0.7)',
            borderRadius: '9999px',
            border: '1px solid var(--border-subtle)',
            fontSize: '0.78rem'
          }}>
            <Cpu size={14} color="#06b6d4" />
            <span style={{ color: 'var(--text-secondary)' }}>Paillier:</span>
            <span style={{ fontWeight: 600, color: '#38bdf8' }}>512-bit BigInt</span>
          </div>
        </div>
      </div>

      {/* Navigation Bar Tabs */}
      <div style={{
        maxWidth: '1280px',
        margin: '0 auto',
        padding: '0 24px',
        display: 'flex',
        gap: '8px',
        overflowX: 'auto'
      }}>
        {[
          { id: 'register', label: '1. Padrón & Registro', icon: KeyRound },
          { id: 'booth', label: '2. Cabina de Votación', icon: ShieldCheck },
          { id: 'audit', label: '3. Recibo & Auditoría Ledger', icon: Database },
          { id: 'homomorphic', label: '4. Laboratorio Homomórfico', icon: Cpu }
        ].map(tab => {
          const Icon = tab.icon;
          const isActive = activeTab === tab.id;
          return (
            <button
              key={tab.id}
              onClick={() => setActiveTab(tab.id)}
              id={`tab-${tab.id}`}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                padding: '12px 18px',
                background: isActive ? 'rgba(6, 182, 212, 0.12)' : 'transparent',
                border: 'none',
                borderBottom: isActive ? '2px solid var(--accent-cyan)' : '2px solid transparent',
                color: isActive ? '#38bdf8' : 'var(--text-secondary)',
                fontWeight: isActive ? 600 : 500,
                fontSize: '0.88rem',
                cursor: 'pointer',
                transition: 'all 0.2s',
                whiteSpace: 'nowrap'
              }}
            >
              <Icon size={16} color={isActive ? '#38bdf8' : 'var(--text-muted)'} />
              {tab.label}
            </button>
          );
        })}
      </div>
    </header>
  );
}
