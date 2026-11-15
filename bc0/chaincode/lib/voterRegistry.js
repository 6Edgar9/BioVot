'use strict';
const { Contract } = require('fabric-contract-api');

class VoterRegistry extends Contract {
    constructor() {
        super('VoterRegistry');
    }

    async registerVoter(ctx, voterIdHash, biometricHash, eligibilityProof) {
        // Validar que el invoker sea de OrgONPEMSP u OrgJNEMSP
        const mspId = ctx.clientIdentity.getMSPID();
        if (mspId !== 'OrgONPEMSP' && mspId !== 'OrgJNEMSP') {
            throw new Error(`Unauthorized: Invoker MSP ${mspId} is not allowed to register voters`);
        }

        // Validar que sea un administrador usando el DN del certificado
        const certId = ctx.clientIdentity.getID();
        const isClientAdmin = certId.includes('OU=admin') || certId.includes('Admin');
        if (!isClientAdmin) {
            throw new Error('Unauthorized: Only administrators can register voters');
        }

        const voterKey = ctx.stub.createCompositeKey('VOTER', [voterIdHash]);
        const voterBytes = await ctx.stub.getState(voterKey);
        
        if (voterBytes && voterBytes.length > 0) {
            throw new Error(`Voter ${voterIdHash} is already registered`);
        }

        const timestamp = ctx.stub.getTxTimestamp();
        let seconds = timestamp.seconds;
        if (typeof seconds === 'object' && seconds.low !== undefined) {
            seconds = seconds.low;
        }

        const voterData = {
            docType: 'VOTER',
            voterIdHash,
            biometricHash,
            isEligible: true,
            registeredAt: { seconds, nanos: timestamp.nanos },
            eligibilityProof
        };

        await ctx.stub.putState(voterKey, Buffer.from(JSON.stringify(voterData)));
        return JSON.stringify(voterData);
    }

    async isEligible(ctx, voterIdHash) {
        const voterKey = ctx.stub.createCompositeKey('VOTER', [voterIdHash]);
        const voterBytes = await ctx.stub.getState(voterKey);
        if (!voterBytes || voterBytes.length === 0) {
            return false;
        }
        const voter = JSON.parse(voterBytes.toString('utf8'));
        return voter.isEligible === true;
    }
}
module.exports = VoterRegistry;
