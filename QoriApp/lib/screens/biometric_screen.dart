import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'voting_screen.dart';

class BiometricScreen extends StatefulWidget {
  const BiometricScreen({super.key});

  @override
  State<BiometricScreen> createState() => _BiometricScreenState();
}

class _BiometricScreenState extends State<BiometricScreen> {
  bool _isLoading = false;
  String? _statusMessage;
  final String _gatewayUrl = 'http://localhost:3000';

  Future<void> _validateBiometric() async {
    setState(() {
      _isLoading = true;
      _statusMessage = 'Escaneando rostro y generando vector biométrico...';
    });

    try {
      await Future.delayed(const Duration(milliseconds: 900));

      setState(() {
        _statusMessage = 'Conectando con QoriGateway (POST /auth/biometric)...';
      });

      final url = Uri.parse('$_gatewayUrl/auth/biometric');
      final payload = jsonEncode({
        'device_id': 'qoriapp-voter-node-01',
        'biometric_vector': 'mock_sha256_electoral_face_descriptor_9a8b7c',
        'timestamp': DateTime.now().toIso8601String(),
      });

      http.Response response;
      try {
        response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: payload,
        ).timeout(const Duration(seconds: 4));
      } catch (networkError) {
        if (!mounted) return;
        _showSimulatedBypassDialog(networkError.toString());
        return;
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body);
        final nullifierSeed = data['nullifier_seed']?.toString() ??
            'seed_zkp_${DateTime.now().millisecondsSinceEpoch}';

        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => VotingScreen(nullifierSeed: nullifierSeed),
          ),
        );
      } else {
        throw Exception('El servidor respondió con código: ${response.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      _showSimulatedBypassDialog(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showSimulatedBypassDialog(String errorDetail) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF131B2E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF00E5FF), width: 1),
        ),
        title: Row(
          children: const [
            Icon(Icons.wifi_tethering_error_rounded, color: Color(0xFFFFAB00)),
            SizedBox(width: 8),
            Text('Conexión Gateway', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'No se detectó respuesta de QoriGateway en http://localhost:3000. ¿Deseas ingresar a la votación con una semilla criptográfica simulada para validar la UI?',
              style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0E17),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Detalle: $errorDetail',
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Reintentar', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              final simulatedSeed = 'zkp_nullifier_seed_${DateTime.now().millisecondsSinceEpoch}';
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => VotingScreen(nullifierSeed: simulatedSeed),
                ),
              );
            },
            child: const Text('Continuar con Semilla Mock'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Autenticación Biométrica'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Validación de Identidad Facial',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Acerque su rostro al visor. El vector biométrico será verificado contra el registro electoral para generar su Nullifier.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                  ),
                  const SizedBox(height: 36),
                  Container(
                    width: 250,
                    height: 250,
                    decoration: BoxDecoration(
                      color: const Color(0xFF131B2E),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _isLoading ? const Color(0xFF00E676) : const Color(0xFF00E5FF),
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (_isLoading ? const Color(0xFF00E676) : const Color(0xFF00E5FF))
                              .withValues(alpha: 0.25),
                          blurRadius: 30,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          Icons.face_retouching_natural,
                          size: 130,
                          color: _isLoading
                              ? const Color(0xFF00E676).withValues(alpha: 0.8)
                              : const Color(0xFF00E5FF).withValues(alpha: 0.8),
                        ),
                        if (_isLoading)
                          const SizedBox(
                            width: 210,
                            height: 210,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00E676)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (_isLoading) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131B2E),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF00E676).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              _statusMessage ?? 'Procesando...',
                              style: const TextStyle(
                                color: Color(0xFF00E676),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _validateBiometric,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(_isLoading ? 'Verificando...' : 'Validar Biometría'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Endpoint: POST $_gatewayUrl/auth/biometric',
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
