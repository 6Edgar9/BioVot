import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:qoriapp/utils/qori_proof_ffi.dart';

void main() {
  test('QoriProof FFI native Paillier encryption returns valid ciphertext and ZKP', () {
    const vote = '1';
    const pubN =
        '314159265358979323846264338327950288419716939937510582097494'
        '459230781640628620899862803482534211706798214808651328230664';
    const pubG =
        '314159265358979323846264338327950288419716939937510582097494'
        '459230781640628620899862803482534211706798214808651328230665';

    final jsonResult = QoriProofFFI.encryptVote(vote, pubN, pubG);
    final data = jsonDecode(jsonResult) as Map<String, dynamic>;

    expect(data.containsKey('ciphertext'), isTrue);
    expect(data.containsKey('zkp'), isTrue);
    expect(data['ciphertext'].toString().length, greaterThan(200));
    expect(data['zkp'].toString().isNotEmpty, isTrue);
  });
}
