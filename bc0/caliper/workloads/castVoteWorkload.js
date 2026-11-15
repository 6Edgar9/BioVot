'use strict';

const { WorkloadModuleBase } = require('@hyperledger/caliper-core');
const crypto = require('crypto');

/**
 * Workload module para medir el rendimiento y latencia bajo estrés de VoteCast:castVote.
 * Garantiza que cada Nullifier sea estrictamente único para evitar errores 409 intencionales.
 */
class CastVoteWorkload extends WorkloadModuleBase {
    constructor() {
        super();
        this.txIndex = 0;
        // Muestra de ciphertext homomórfico Paillier de 308 dígitos representativo del cliente
        this.sampleCiphertext = "74978687057821379946771264924627950576638538998246832361889787914479902509566744321348259335859566293542352679991717387009758666980808620337701336458882678970477091538395927174351318706214863626243683890539301044855670131789156316551795477426357361139436369252475415661732519809224760784955862341086664042431";
    }

    async initializeWorkloadModule(workerIndex, totalWorkers, roundIndex, roundArguments, sutAdapter, sutContext) {
        await super.initializeWorkloadModule(workerIndex, totalWorkers, roundIndex, roundArguments, sutAdapter, sutContext);
    }

    async submitTransaction() {
        this.txIndex++;
        const uniqueSeed = `vote_${this.workerIndex}_${this.txIndex}_${Date.now()}_${Math.random()}`;
        
        // Nullifier determinista y único por transacción
        const nullifier = crypto.createHash('sha256').update(`NULLIFIER:${uniqueSeed}`).digest('hex');
        const proofData = crypto.createHash('sha256').update(`PROOF:${uniqueSeed}`).digest('hex');

        const request = {
            contractId: 'votingcc',
            contractFunction: 'VoteCast:castVote',
            invokerIdentity: 'admin',
            invokerMspId: 'OrgJNEMSP',
            contractArguments: [nullifier, this.sampleCiphertext, proofData],
            readOnly: false
        };

        await this.sutAdapter.sendRequests(request);
    }

    async cleanupWorkloadModule() {
        // Cleanup si es necesario
    }
}

function createWorkloadModule() {
    return new CastVoteWorkload();
}

module.exports.createWorkloadModule = createWorkloadModule;
