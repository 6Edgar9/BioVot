'use strict';

const { WorkloadModuleBase } = require('@hyperledger/caliper-core');
const crypto = require('crypto');

/**
 * Workload module para medir el rendimiento y latencia de lectura/auditoría pública con VoteCast:getVote.
 */
class GetVoteWorkload extends WorkloadModuleBase {
    constructor() {
        super();
        this.txIndex = 0;
        this.knownNullifiers = [];
        this.sampleCiphertext = "74978687057821379946771264924627950576638538998246832361889787914479902509566744321348259335859566293542352679991717387009758666980808620337701336458882678970477091538395927174351318706214863626243683890539301044855670131789156316551795477426357361139436369252475415661732519809224760784955862341086664042431";
    }

    async initializeWorkloadModule(workerIndex, totalWorkers, roundIndex, roundArguments, sutAdapter, sutContext) {
        await super.initializeWorkloadModule(workerIndex, totalWorkers, roundIndex, roundArguments, sutAdapter, sutContext);

        // Pre-sembrar votos para asegurar lecturas de claves reales persistidas en el World State
        const countToPreseed = roundArguments?.preseedCount || 10;
        for (let i = 0; i < countToPreseed; i++) {
            const seed = `preseed_audit_${this.workerIndex}_${i}_${Date.now()}`;
            const nullifier = crypto.createHash('sha256').update(seed).digest('hex');
            const proof = crypto.createHash('sha256').update(`proof_${seed}`).digest('hex');

            try {
                await this.sutAdapter.sendRequests({
                    contractId: 'votingcc',
                    contractFunction: 'VoteCast:castVote',
                    invokerIdentity: 'admin',
                    invokerMspId: 'OrgJNEMSP',
                    contractArguments: [nullifier, this.sampleCiphertext, proof],
                    readOnly: false
                });
                this.knownNullifiers.push(nullifier);
            } catch (err) {
                // Si ya existe o falla el preseed, continuar
            }
        }

        // Si por alguna razón no se pre-sembraron nuevos, usar nullifier conocido validado previamente
        if (this.knownNullifiers.length === 0) {
            this.knownNullifiers.push('b42c2d3acdc0ce8ccf5092f85228825f511c924085bb9ca19bfaf16a1489a9d6');
        }
    }

    async submitTransaction() {
        this.txIndex++;
        const targetNullifier = this.knownNullifiers[this.txIndex % this.knownNullifiers.length];

        const request = {
            contractId: 'votingcc',
            contractFunction: 'VoteCast:getVote',
            invokerIdentity: 'admin',
            invokerMspId: 'OrgJNEMSP',
            contractArguments: [targetNullifier],
            readOnly: true
        };

        await this.sutAdapter.sendRequests(request);
    }

    async cleanupWorkloadModule() {
        // Cleanup si es necesario
    }
}

function createWorkloadModule() {
    return new GetVoteWorkload();
}

module.exports.createWorkloadModule = createWorkloadModule;
