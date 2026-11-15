const grpc = require('@grpc/grpc-js');
const { connect, signers } = require('@hyperledger/fabric-gateway');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

require('dotenv').config();

const peerEndpoint = process.env.PEER_ENDPOINT || 'localhost:7051';
const peerHostAlias = process.env.PEER_HOST_ALIAS || 'peer0.orgjne.example.com';
const channelName = process.env.CHANNEL_NAME || 'votingchannel';
const chaincodeName = process.env.CHAINCODE_NAME || 'votingcc';
const mspId = process.env.MSP_ID || 'OrgJNEMSP';

// Paths are resolved relative to the backend root directory (where package.json lies)
const rootDir = path.resolve(__dirname, '..');
const tlsCertPath = path.resolve(rootDir, process.env.TLS_CERT_PATH);
const certPath = path.resolve(rootDir, process.env.USER_CERT_PATH);
const keyDirectoryPath = path.resolve(rootDir, process.env.USER_KEY_DIR_PATH);

async function newGrpcConnection() {
    const tlsRootCert = await fs.promises.readFile(tlsCertPath);
    const tlsCredentials = grpc.credentials.createSsl(tlsRootCert);
    return new grpc.Client(peerEndpoint, tlsCredentials, {
        'grpc.ssl_target_name_override': peerHostAlias,
    });
}

async function newIdentity() {
    const cert = await fs.promises.readFile(certPath);
    return { mspId, credentials: cert };
}

async function newSigner() {
    const files = await fs.promises.readdir(keyDirectoryPath);
    const keyFile = files.find(file => file.endsWith('_sk'));
    if (!keyFile) throw new Error(`Keystore is missing the private key in ${keyDirectoryPath}`);
    const keyPath = path.join(keyDirectoryPath, keyFile);
    const privateKeyPem = await fs.promises.readFile(keyPath);
    const privateKey = crypto.createPrivateKey(privateKeyPem);
    return signers.newPrivateKeySigner(privateKey);
}

let gateway, network, contract;

async function initFabricGateway() {
    const client = await newGrpcConnection();
    const identity = await newIdentity();
    const signer = await newSigner();

    gateway = connect({
        client,
        identity,
        signer,
        // Configura tiempos de espera modernos
        evaluateOptions: () => {
            return { deadline: Date.now() + 5000 }; 
        },
        endorseOptions: () => {
            return { deadline: Date.now() + 15000 };
        },
        submitOptions: () => {
            return { deadline: Date.now() + 5000 };
        },
        commitStatusOptions: () => {
            return { deadline: Date.now() + 60000 };
        },
    });

    network = gateway.getNetwork(channelName);
    contract = network.getContract(chaincodeName);
    console.log('--- Connected to Hyperledger Fabric gateway successfully. ---');
}

const textDecoder = new TextDecoder();

async function registerVoter(voterIdHash, biometricHash, proofData) {
    if (!contract) throw new Error("Gateway not initialized");
    const resultBytes = await contract.submitTransaction('VoterRegistry:registerVoter', voterIdHash, biometricHash, proofData);
    return JSON.parse(textDecoder.decode(resultBytes));
}

async function castVote(nullifier, encryptedVote, proofData) {
    if (!contract) throw new Error("Gateway not initialized");
    try {
        const resultBytes = await contract.submitTransaction('VoteCast:castVote', nullifier, encryptedVote, proofData);
        // The chaincode returns the txId as string
        return textDecoder.decode(resultBytes);
    } catch (error) {
        // En Fabric Gateway, los errores del chaincode se traen encapsulados en el mensaje o details
        const message = error.details ? error.details[0]?.message : error.message;
        if (message && message.includes('DOUBLE_VOTING_DETECTED')) {
            throw new Error('DOUBLE_VOTING_DETECTED');
        }
        throw error;
    }
}

async function getVote(nullifier) {
    if (!contract) throw new Error("Gateway not initialized");
    try {
        const resultBytes = await contract.evaluateTransaction('VoteCast:getVote', nullifier);
        return JSON.parse(textDecoder.decode(resultBytes));
    } catch (error) {
        const message = error.details ? error.details[0]?.message : error.message;
        if (message && message.includes('does not exist')) {
            return null;
        }
        throw error;
    }
}

async function isEligible(voterIdHash) {
    if (!contract) throw new Error("Gateway not initialized");
    const resultBytes = await contract.evaluateTransaction('VoterRegistry:isEligible', voterIdHash);
    return textDecoder.decode(resultBytes) === 'true';
}

function getContract() {
    return contract;
}

module.exports = {
    initFabricGateway,
    registerVoter,
    castVote,
    getVote,
    isEligible,
    getContract
};
