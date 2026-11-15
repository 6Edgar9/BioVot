'use strict';

const sinon = require('sinon');
const chai = require('chai');
const sinonChai = require('sinon-chai');
const expect = chai.expect;

chai.use(sinonChai);

const { Context } = require('fabric-contract-api');
const { ChaincodeStub, ClientIdentity } = require('fabric-shim');

const VoterRegistry = require('../lib/voterRegistry');
const VoteCast = require('../lib/voteCast');

describe('Voting System Chaincode', () => {
    let ctx, stub, clientIdentity;
    let voterRegistry, voteCast;

    beforeEach(() => {
        ctx = sinon.createStubInstance(Context);
        stub = sinon.createStubInstance(ChaincodeStub);
        clientIdentity = sinon.createStubInstance(ClientIdentity);

        ctx.stub = stub;
        ctx.clientIdentity = clientIdentity;

        voterRegistry = new VoterRegistry();
        voteCast = new VoteCast();

        stub.getTxTimestamp.returns({ seconds: { low: 1630000000 }, nanos: 0 });
        stub.getTxID.returns('MOCK_TX_ID_12345');
    });

    describe('VoterRegistry', () => {
        it('should register a valid voter if invoker is Admin of OrgONPE', async () => {
            clientIdentity.getMSPID.returns('OrgONPEMSP');
            clientIdentity.getID.returns('x509::CN=Admin@orgonpe.example.com,OU=admin');
            
            stub.createCompositeKey.withArgs('VOTER', ['hash1']).returns('VOTER_hash1');
            stub.getState.withArgs('VOTER_hash1').resolves(Buffer.alloc(0));

            const response = await voterRegistry.registerVoter(ctx, 'hash1', 'bio1', 'proof1');
            const data = JSON.parse(response);

            expect(data.isEligible).to.be.true;
            expect(stub.putState).to.have.been.calledOnce;
        });

        it('should reject registration if invoker is not Admin', async () => {
            clientIdentity.getMSPID.returns('OrgONPEMSP');
            clientIdentity.getID.returns('x509::CN=User1@orgonpe.example.com,OU=client');
            
            try {
                await voterRegistry.registerVoter(ctx, 'hash1', 'bio1', 'proof1');
                expect.fail('Should have thrown');
            } catch (err) {
                expect(err.message).to.equal('Unauthorized: Only administrators can register voters');
            }
        });

        it('should return true for eligible voter', async () => {
            stub.createCompositeKey.withArgs('VOTER', ['hash2']).returns('VOTER_hash2');
            const mockData = { isEligible: true };
            stub.getState.withArgs('VOTER_hash2').resolves(Buffer.from(JSON.stringify(mockData)));

            const isEligible = await voterRegistry.isEligible(ctx, 'hash2');
            expect(isEligible).to.be.true;
        });
    });

    describe('VoteCast', () => {
        it('should cast a valid vote and return TX ID', async () => {
            stub.createCompositeKey.withArgs('VOTE', ['null1']).returns('VOTE_null1');
            stub.getState.withArgs('VOTE_null1').resolves(Buffer.alloc(0));

            const txId = await voteCast.castVote(ctx, 'null1', 'encrypted1', 'proof1');
            
            expect(txId).to.equal('MOCK_TX_ID_12345');
            expect(stub.putState).to.have.been.calledOnce;
            expect(stub.setEvent).to.have.been.calledWith('VoteCasted');
        });

        it('should reject vote if nullifier already exists (DOUBLE_VOTING_DETECTED)', async () => {
            stub.createCompositeKey.withArgs('VOTE', ['null1']).returns('VOTE_null1');
            stub.getState.withArgs('VOTE_null1').resolves(Buffer.from('existing_vote_data'));

            try {
                await voteCast.castVote(ctx, 'null1', 'encrypted2', 'proof2');
                expect.fail('Should have thrown');
            } catch (err) {
                expect(err.message).to.equal('DOUBLE_VOTING_DETECTED');
            }
        });

        it('should return vote data for getVote', async () => {
            stub.createCompositeKey.withArgs('VOTE', ['null1']).returns('VOTE_null1');
            const mockVote = { nullifier: 'null1', txId: 'MOCK' };
            stub.getState.withArgs('VOTE_null1').resolves(Buffer.from(JSON.stringify(mockVote)));

            const res = await voteCast.getVote(ctx, 'null1');
            expect(JSON.parse(res).txId).to.equal('MOCK');
        });
    });
});
