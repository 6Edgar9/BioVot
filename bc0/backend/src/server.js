const express = require('express');
const cors = require('cors');
const { initFabricGateway, registerVoter, castVote, getVote, getContract } = require('./fabricService');

require('dotenv').config();

const app = express();
app.use(cors());
app.use(express.json());

// Init Fabric Gateway on startup
initFabricGateway().catch(err => {
    console.error("Failed to connect to Fabric Gateway:", err);
    process.exit(1);
});

app.post('/api/voter/register', async (req, res) => {
    try {
        const { voterIdHash, biometricHash, proofData } = req.body;
        if (!voterIdHash || !biometricHash || !proofData) {
            return res.status(400).json({ error: "Missing required fields" });
        }
        
        await registerVoter(voterIdHash, biometricHash, proofData);
        res.status(201).json({ success: true, message: "Votante registrado" });
    } catch (error) {
        if (error.message.includes('is already registered')) {
            return res.status(409).json({ error: "Votante ya registrado" });
        }
        res.status(500).json({ error: error.message });
    }
});

app.post('/api/vote', async (req, res) => {
    try {
        const { nullifier, encryptedVote, proofData } = req.body;
        if (!nullifier || !encryptedVote || !proofData) {
            return res.status(400).json({ error: "Missing required fields" });
        }

        const txId = await castVote(nullifier, encryptedVote, proofData);
        res.status(201).json({ success: true, txId, nullifier });
    } catch (error) {
        if (error.message === 'DOUBLE_VOTING_DETECTED') {
            return res.status(409).json({ error: "El voto ya ha sido emitido con este nullifier" });
        }
        res.status(500).json({ error: error.message });
    }
});

app.get('/api/vote/:nullifier', async (req, res) => {
    try {
        const { nullifier } = req.params;
        const vote = await getVote(nullifier);
        if (!vote) {
            return res.status(404).json({ error: "Voto no encontrado" });
        }
        res.status(200).json(vote);
    } catch (error) {
        res.status(500).json({ error: error.message });
    }
});

app.get('/api/health', (req, res) => {
    const isConnected = !!getContract();
    if (isConnected) {
        res.status(200).json({ status: "UP", channel: process.env.CHANNEL_NAME || 'votingchannel' });
    } else {
        res.status(503).json({ status: "DOWN", message: "Gateway not initialized" });
    }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
    console.log(`Voting REST API Backend listening on port ${PORT}`);
});
