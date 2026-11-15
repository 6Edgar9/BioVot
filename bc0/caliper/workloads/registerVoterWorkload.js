'use strict';

const { WorkloadModuleBase } = require('@hyperledger/caliper-core');
const crypto = require('crypto');

/**
 * Workload module para medir el rendimiento de registro masivo de votantes en VoterRegistry.
 */
class RegisterVoterWorkload extends WorkloadModuleBase {
    constructor() {
        super();
        this.txIndex = 0;
    }

    async initializeWorkloadModule(workerIndex, totalWorkers, roundIndex, roundArguments, sutAdapter, sutContext) {
        await super.initializeWorkloadModule(workerIndex, totalWorkers, roundIndex, roundArguments, sutAdapter, sutContext);
    }

    async submitTransaction() {
        this.txIndex++;
        const uniqueId = `voter_${this.workerIndex}_${this.txIndex}_${Date.now()}_${Math.random()}`;
        
        // Generación de hashes representativos
        const voterIdHash = crypto.createHash('sha256').update(`DNI:${uniqueId}`).digest('hex');
        const biometricHash = crypto.createHash('sha256').update(`BIO:${uniqueId}`).digest('hex');
        const proofData = crypto.createHash('sha256').update(`PROOF:${uniqueId}`).digest('hex');

        const request = {
            contractId: 'votingcc',
            contractFunction: 'VoterRegistry:registerVoter',
            invokerIdentity: 'admin',
            invokerMspId: 'OrgJNEMSP',
            contractArguments: [voterIdHash, biometricHash, proofData],
            readOnly: false
        };

        await this.sutAdapter.sendRequests(request);
    }

    async cleanupWorkloadModule() {
        // Cleanup si es necesario
    }
}

function createWorkloadModule() {
    return new RegisterVoterWorkload();
}

module.exports.createWorkloadModule = createWorkloadModule;
