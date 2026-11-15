// ==============================================================================
// test_ffi.dart
// Script de prueba y validación del puente FFI (C++ QoriProof -> Dart -> Node.js Gateway)
// ==============================================================================

import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../lib/utils/qori_proof_ffi.dart';

void main(List<String> args) async {
  print('======================================================================');
  print(' [QoriProof Mobile Cryptographic Bridge - Dart FFI Test]');
  print('======================================================================');

  final gatewayHost = Platform.environment['QORI_GATEWAY_URL'] ??
      (args.isNotEmpty ? args[0] : 'http://localhost:3000');

  print('[*] Gateway URL objetivo: $gatewayHost');

  // Parámetros criptográficos de prueba (Paillier 120 dígitos decimales)
  const vote = '1';
  const pubN =
      '314159265358979323846264338327950288419716939937510582097494'
      '459230781640628620899862803482534211706798214808651328230664';
  const pubG =
      '314159265358979323846264338327950288419716939937510582097494'
      '459230781640628620899862803482534211706798214808651328230665';

  print('[*] Voto en texto plano  : $vote (Candidato 01 - Dra. Elena Ramos)');
  print('[*] Módulo público N      : ${pubN.substring(0, 24)}...${pubN.substring(pubN.length - 16)} (${pubN.length} dígitos)');
  print('[*] Generador público G   : N + 1');
  print('[*] Invocando función C++ nativa encrypt_vote_ffi vía Dart FFI...');

  final stopwatch = Stopwatch()..start();
  final jsonResult = QoriProofFFI.encryptVote(vote, pubN, pubG);
  stopwatch.stop();

  final latencyMs = stopwatch.elapsedMicroseconds / 1000.0;
  print('[+] Cifrado completado en: ${latencyMs.toStringAsFixed(3)} ms (Zero-Allocation Bridge)');
  print('[+] Respuesta cruda JSON de C++:\n$jsonResult\n');

  final Map<String, dynamic> parsed;
  try {
    parsed = jsonDecode(jsonResult) as Map<String, dynamic>;
  } catch (e) {
    print('[-] Error decodificando JSON de C++: $e');
    exit(1);
  }

  if (parsed.containsKey('error')) {
    print('[-] Error criptográfico devuelto por C++: ${parsed['error']}');
    exit(1);
  }

  final ciphertext = parsed['ciphertext'] as String;
  final zkp = parsed['zkp'] as String;
  final nullifier = '0xnullifier_mobile_${DateTime.now().millisecondsSinceEpoch}_${pid}';

  print('------------------------- REPORTE CRIPTOGRÁFICO ----------------------');
  print('[+] Nullifier generado    : $nullifier');
  print('[+] Longitud Ciphertext   : ${ciphertext.length} dígitos decimales');
  print('[+] Ciphertext preview    : ${ciphertext.substring(0, 32)}...${ciphertext.substring(ciphertext.length - 16)}');
  print('[+] ZKP Proof             : $zkp');
  print('----------------------------------------------------------------------');

  final castUrl = Uri.parse('$gatewayHost/vote/cast');
  print('[*] Enviando transacción HTTP POST a $castUrl...');

  try {
    final payload = jsonEncode({
      'nullifier': nullifier,
      'ciphertext': ciphertext,
      'zkp': zkp,
    });

    final response = await http.post(
      castUrl,
      headers: {'Content-Type': 'application/json'},
      body: payload,
    ).timeout(const Duration(seconds: 15));

    print('[+] Código de estado HTTP : ${response.statusCode}');
    print('[+] Respuesta de Gateway   : ${response.body}');

    if (response.statusCode >= 200 && response.statusCode < 300) {
      print('\n======================================================================');
      print(' [SUCCESS] ¡Voto cifrado en C++ y asentado con éxito en Fabric v2.5!');
      print('======================================================================');
    } else {
      print('[-] Error reportado por QoriGateway: ${response.statusCode}');
      exit(1);
    }
  } catch (e) {
    print('[-] Error comunicando con QoriGateway: $e');
    exit(1);
  }
}
