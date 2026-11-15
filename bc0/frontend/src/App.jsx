import React, { useState } from 'react';
import Navbar from './components/Navbar';
import VoterRegistration from './components/VoterRegistration';
import VotingBooth from './components/VotingBooth';
import AuditReceipt from './components/AuditReceipt';
import HomomorphicDemo from './components/HomomorphicDemo';

const BACKEND_URL = 'http://localhost:3000';

export default function App() {
  const [activeTab, setActiveTab] = useState('register');
  const [voterSecret, setVoterSecret] = useState('');
  const [receiptData, setReceiptData] = useState(null);

  const handleVoteSuccess = (receipt) => {
    setReceiptData(receipt);
    setActiveTab('audit');
  };

  return (
    <div style={{ display: 'flex', flexDirection: 'column', minHeight: '100vh' }}>
      {/* Top Navigation Bar with Fabric & Crypto Status */}
      <Navbar 
        activeTab={activeTab} 
        setActiveTab={setActiveTab} 
        backendUrl={BACKEND_URL} 
      />

      {/* Main Content Area */}
      <main style={{ flex: 1, padding: '24px 16px' }}>
        {activeTab === 'register' && (
          <VoterRegistration 
            backendUrl={BACKEND_URL}
            voterSecret={voterSecret}
            setVoterSecret={setVoterSecret}
            onNavigateToBooth={() => setActiveTab('booth')}
          />
        )}

        {activeTab === 'booth' && (
          <VotingBooth 
            backendUrl={BACKEND_URL}
            voterSecret={voterSecret}
            setVoterSecret={setVoterSecret}
            onVoteSuccess={handleVoteSuccess}
          />
        )}

        {activeTab === 'audit' && (
          <AuditReceipt 
            backendUrl={BACKEND_URL}
            receiptData={receiptData}
            onBackToBooth={() => setActiveTab('booth')}
          />
        )}

        {activeTab === 'homomorphic' && (
          <HomomorphicDemo />
        )}
      </main>

      {/* Footer */}
      <footer style={{
        borderTop: '1px solid var(--border-subtle)',
        background: 'rgba(10, 15, 29, 0.95)',
        padding: '24px',
        textAlign: 'center',
        fontSize: '0.8rem',
        color: 'var(--text-muted)'
      }}>
        <div style={{ maxWidth: '1200px', margin: '0 auto', display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px' }}>
          <div>
            <strong>VotBio Architecture:</strong> Red Hyperledger Fabric v2.5 Raft (OrgJNE, OrgONPE, OrgVeeduria).
          </div>
          <div>
            Criptografía de Curva / Paillier Homomórfico &middot; Zero-Knowledge Nullifier Verification
          </div>
        </div>
      </footer>
    </div>
  );
}
