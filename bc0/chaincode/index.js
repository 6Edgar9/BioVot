'use strict';

const VoterRegistry = require('./lib/voterRegistry');
const VoteCast = require('./lib/voteCast');

module.exports.VoterRegistry = VoterRegistry;
module.exports.VoteCast = VoteCast;

// Definición de contratos exportados al motor de Fabric
module.exports.contracts = [VoterRegistry, VoteCast];
