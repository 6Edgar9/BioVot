#!/bin/bash

BASE_URL="http://localhost:3000/api"

echo "==================================="
echo "1. Health check"
echo "==================================="
curl -s -X GET $BASE_URL/health | grep --color=auto "UP" || echo "Failed"
echo -e "\n"

echo "==================================="
echo "2. Registro de un nuevo votante"
echo "==================================="
curl -s -X POST $BASE_URL/voter/register \
  -H "Content-Type: application/json" \
  -d '{"voterIdHash": "hash_voter_backend_1", "biometricHash": "bio_1", "proofData": "proof_1"}'
echo -e "\n"

echo "==================================="
echo "3. Emisión de un voto válido"
echo "==================================="
curl -s -X POST $BASE_URL/vote \
  -H "Content-Type: application/json" \
  -d '{"nullifier": "nullifier_backend_1", "encryptedVote": "0xABCDEF", "proofData": "zkp_1"}'
echo -e "\n"

echo "==================================="
echo "4. Intento de reemisión con el mismo nullifier (Debe devolver 409 Conflict)"
echo "==================================="
curl -s -X POST $BASE_URL/vote \
  -w "\nHTTP Status: %{http_code}" \
  -H "Content-Type: application/json" \
  -d '{"nullifier": "nullifier_backend_1", "encryptedVote": "0x999999", "proofData": "zkp_fake"}'
echo -e "\n\n"

echo "==================================="
echo "5. Consulta GET del voto por nullifier (Auditoría)"
echo "==================================="
curl -s -X GET $BASE_URL/vote/nullifier_backend_1
echo -e "\n"
