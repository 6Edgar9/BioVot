'use strict';
const { Contract } = require('fabric-contract-api');

class VoteCast extends Contract {
    constructor() {
        super('VoteCast');
    }

    async castVote(ctx, nullifier, encryptedVote, proofData) {
        // REGLA DE PRIVACIDAD: Este método NO recibe ni registra voterIdHash
        
        const voteKey = ctx.stub.createCompositeKey('VOTE', [nullifier]);
        const nullifierBytes = await ctx.stub.getState(voteKey);
        
        if (nullifierBytes && nullifierBytes.length > 0) {
            throw new Error('DOUBLE_VOTING_DETECTED');
        }

        const txId = ctx.stub.getTxID();
        const timestamp = ctx.stub.getTxTimestamp();
        let seconds = timestamp.seconds;
        if (typeof seconds === 'object' && seconds.low !== undefined) {
            seconds = seconds.low;
        }
        
        const voteRecord = {
            docType: 'VOTE',
            nullifier,
            encryptedVote,
            proofData,
            timestamp: { seconds, nanos: timestamp.nanos },
            txId
        };

        await ctx.stub.putState(voteKey, Buffer.from(JSON.stringify(voteRecord)));

        const eventPayload = { nullifier, txId };
        ctx.stub.setEvent('VoteCasted', Buffer.from(JSON.stringify(eventPayload)));

        return txId;
    }

    async getVote(ctx, nullifier) {
        const voteKey = ctx.stub.createCompositeKey('VOTE', [nullifier]);
        const voteBytes = await ctx.stub.getState(voteKey);
        if (!voteBytes || voteBytes.length === 0) {
            throw new Error(`The vote with nullifier ${nullifier} does not exist`);
        }
        return voteBytes.toString('utf8');
    }

    async getTally(ctx) {
        const iterator = await ctx.stub.getStateByPartialCompositeKey('VOTE', []);
        const allVotes = [];
        
        let result = await iterator.next();
        while (!result.done) {
            const strValue = Buffer.from(result.value.value).toString('utf8');
            let record;
            try {
                record = JSON.parse(strValue);
            } catch (err) {
                record = strValue;
            }
            allVotes.push(record);
            result = await iterator.next();
        }
        await iterator.close();
        return JSON.stringify(allVotes);
    }
}
module.exports = VoteCast;
