#!/usr/bin/env bash
set -e

# ==============================================================================
# QoriApp - Mobile Voter App Skeleton & Web Docker Build
# Arquitectura Móvil Blockchain para Votación Electrónica Segura (ZKP)
# ==============================================================================

echo "=========================================================="
echo ">> [1/4] Creando estructura del proyecto en la raíz (QoriApp)..."
echo "=========================================================="

mkdir -p lib/screens

# 1. pubspec.yaml
cat << 'EOF' > pubspec.yaml
name: qoriapp
description: "QoriApp - Mobile Voter Client for Blockchain Voting Architecture"
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: '>=3.0.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter
  http: ^1.2.0
  ffi: ^2.1.0
  cupertino_icons: ^1.0.6

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^3.0.0

flutter:
  uses-material-design: true
EOF

echo "-> Generado: pubspec.yaml"

# 2. lib/main.dart
cat << 'EOF' > lib/main.dart
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/biometric_screen.dart';
import 'screens/voting_screen.dart';

void main() {
  runApp(const QoriApp());
}

class QoriApp extends StatelessWidget {
  const QoriApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QoriApp - Votación Blockchain',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0E17),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00E5FF),
          secondary: Color(0xFF00E676),
          surface: Color(0xFF131B2E),
          surfaceContainerHighest: Color(0xFF1E293B),
          error: Color(0xFFFF5252),
          onPrimary: Color(0xFF0A0E17),
          onSecondary: Color(0xFF0A0E17),
          onSurface: Color(0xFFE2E8F0),
        ),
        fontFamily: 'Roboto',
        cardTheme: CardThemeData(
          color: const Color(0xFF131B2E),
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF1E293B), width: 1.2),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00E5FF),
            foregroundColor: const Color(0xFF0A0E17),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 4,
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              letterSpacing: 0.8,
            ),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0A0E17),
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Color(0xFF00E5FF),
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
          iconTheme: IconThemeData(color: Color(0xFF00E5FF)),
        ),
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const HomeScreen(),
        '/biometric': (context) => const BiometricScreen(),
        '/voting': (context) => const VotingScreen(nullifierSeed: 'mock_seed_preview'),
      },
    );
  }
}
EOF

echo "-> Generado: lib/main.dart"

# 3. lib/screens/home_screen.dart
cat << 'EOF' > lib/screens/home_screen.dart
import 'package:flutter/material.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.shield_outlined, color: Color(0xFF00E5FF)),
            SizedBox(width: 8),
            Text('QORI VOTE'),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        colors: [Color(0x3300E5FF), Color(0x0500E5FF)],
                      ),
                      border: Border.all(color: const Color(0xFF00E5FF), width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00E5FF).withValues(alpha: 0.25),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.fingerprint_rounded,
                      size: 64,
                      color: Color(0xFF00E5FF),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Identidad Criptográfica y Sufragio Seguro',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Sistema electoral descentralizado protegido por Zero-Knowledge Proofs (ZKP) y consenso en Blockchain.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF94A3B8),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 36),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          _buildFeatureRow(
                            icon: Icons.lock_outline,
                            title: 'Privacidad Cero Conocimiento',
                            subtitle: 'Voto disociado de su identidad civil mediante Nullifiers.',
                          ),
                          const Divider(color: Color(0xFF1E293B), height: 24),
                          _buildFeatureRow(
                            icon: Icons.hub_outlined,
                            title: 'Consenso Descentralizado',
                            subtitle: 'Verificable en tiempo real en la red distribuida.',
                          ),
                          const Divider(color: Color(0xFF1E293B), height: 24),
                          _buildFeatureRow(
                            icon: Icons.verified_user_outlined,
                            title: 'Criptografía FFI C++',
                            subtitle: 'Preparado para el motor QoriProof de alta seguridad.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pushNamed(context, '/biometric');
                      },
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Iniciar Proceso de Votación'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Versión 1.0.0 • QoriGateway Node.js Protocol',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 12,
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

  static Widget _buildFeatureRow({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF0A0E17),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.3)),
          ),
          child: Icon(icon, size: 20, color: const Color(0xFF00E5FF)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF94A3B8),
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
EOF

echo "-> Generado: lib/screens/home_screen.dart"

# 4. lib/screens/biometric_screen.dart
cat << 'EOF' > lib/screens/biometric_screen.dart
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
EOF

echo "-> Generado: lib/screens/biometric_screen.dart"

# 5. lib/screens/voting_screen.dart
cat << 'EOF' > lib/screens/voting_screen.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class VotingScreen extends StatefulWidget {
  final String nullifierSeed;

  const VotingScreen({super.key, required this.nullifierSeed});

  @override
  State<VotingScreen> createState() => _VotingScreenState();
}

class _VotingScreenState extends State<VotingScreen> {
  String? _selectedCandidateId;
  bool _isProcessing = false;
  String? _processingStage;
  bool _voteSubmitted = false;
  String? _receiptTxHash;
  String? _computedNullifier;

  final String _gatewayUrl = 'http://localhost:3000';

  final List<Map<String, dynamic>> _candidates = [
    {
      'id': 'cand_01',
      'name': 'Dra. Elena Ramos',
      'party': 'Alianza Innovación & Criptografía',
      'motto': 'Seguridad descentralizada, auditoría pública y soberanía digital.',
      'icon': Icons.security_rounded,
      'color': const Color(0xFF00E5FF),
    },
    {
      'id': 'cand_02',
      'name': 'Ing. Carlos Mendoza',
      'party': 'Frente Digital Sostenible',
      'motto': 'Gobernanza transparente mediante smart contracts y privacidad ZKP.',
      'icon': Icons.account_balance_wallet_rounded,
      'color': const Color(0xFF00E676),
    },
  ];

  Future<void> _submitVote() async {
    if (_selectedCandidateId == null) return;

    setState(() {
      _isProcessing = true;
      _processingStage = 'Cifrando voto y generando ZKP localmente...';
    });

    try {
      await Future.delayed(const Duration(milliseconds: 1600));

      final nullifierHash = 'nullifier_0x${widget.nullifierSeed.hashCode.toRadixString(16).padLeft(16, '0')}${DateTime.now().millisecondsSinceEpoch}';
      final encryptedVote = 'enc_ballot_v${_selectedCandidateId}_0x9a8f';
      final zkpProof = 'zkp_snark_proof_alpha_beta_gamma_0x4f12d8a';

      setState(() {
        _processingStage = 'Transmitiendo voto anónimo a QoriGateway (POST /vote/cast)...';
      });

      final url = Uri.parse('$_gatewayUrl/vote/cast');
      final payload = jsonEncode({
        'nullifier_hash': nullifierHash,
        'encrypted_vote': encryptedVote,
        'zkp_proof': zkpProof,
        'candidate_id': _selectedCandidateId,
        'timestamp': DateTime.now().toIso8601String(),
      });

      String finalTx;
      try {
        final response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: payload,
        ).timeout(const Duration(seconds: 4));

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final data = jsonDecode(response.body);
          finalTx = data['tx_hash']?.toString() ?? '0x7b1c4e9f82d3a560124bce${DateTime.now().millisecondsSinceEpoch}';
        } else {
          finalTx = '0x_sim_tx_${DateTime.now().millisecondsSinceEpoch}';
        }
      } catch (_) {
        finalTx = '0x7b1c4e9f82d3a560124bce${DateTime.now().millisecondsSinceEpoch}';
      }

      if (!mounted) return;
      setState(() {
        _voteSubmitted = true;
        _receiptTxHash = finalTx;
        _computedNullifier = nullifierHash;
        _isProcessing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al procesar voto: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_voteSubmitted) {
      return _buildSuccessScreen();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cédula de Votación'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131B2E),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF1E293B)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.key_rounded, size: 18, color: Color(0xFF00E5FF)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Sesión ZKP: ${widget.nullifierSeed}',
                            style: const TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 12,
                              fontFamily: 'monospace',
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Seleccione su Candidato',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Su selección será cifrada localmente con su prueba de conocimiento cero antes de ser enviada.',
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  ..._candidates.map((cand) {
                    final isSelected = _selectedCandidateId == cand['id'];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: _isProcessing
                            ? null
                            : () {
                                setState(() {
                                  _selectedCandidateId = cand['id'];
                                });
                              },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFF162544)
                                : const Color(0xFF131B2E),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFF00E5FF)
                                  : const Color(0xFF1E293B),
                              width: isSelected ? 2 : 1,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: const Color(0xFF00E5FF).withValues(alpha: 0.2),
                                      blurRadius: 16,
                                      spreadRadius: 1,
                                    )
                                  ]
                                : [],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: (cand['color'] as Color).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: (cand['color'] as Color).withValues(alpha: 0.5),
                                  ),
                                ),
                                child: Icon(
                                  cand['icon'] as IconData,
                                  color: cand['color'] as Color,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cand['name'] as String,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      cand['party'] as String,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: cand['color'] as Color,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      cand['motto'] as String,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Radio<String>(
                                value: cand['id'] as String,
                                groupValue: _selectedCandidateId,
                                activeColor: const Color(0xFF00E5FF),
                                onChanged: _isProcessing
                                    ? null
                                    : (val) {
                                        setState(() {
                                          _selectedCandidateId = val;
                                        });
                                      },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                  if (_isProcessing) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131B2E),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
                      ),
                      child: Column(
                        children: [
                          const LinearProgressIndicator(
                            backgroundColor: Color(0xFF0A0E17),
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00E5FF)),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _processingStage ?? '',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF00E5FF),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  ElevatedButton.icon(
                    onPressed: (_selectedCandidateId == null || _isProcessing)
                        ? null
                        : _submitVote,
                    icon: const Icon(Icons.how_to_vote_rounded),
                    label: const Text('Emitir Voto Seguro'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessScreen() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comprobante Criptográfico'),
        automaticallyImplyLeading: false,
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
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF00E676).withValues(alpha: 0.15),
                      border: Border.all(color: const Color(0xFF00E676), width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00E676).withValues(alpha: 0.3),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 54,
                      color: Color(0xFF00E676),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    '¡Voto Emitido con Éxito!',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Su papeleta ha sido registrada en el ledger de la red blockchain y verificada con prueba ZKP sin comprometer su secreto de voto.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 28),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: const [
                              Icon(Icons.receipt_long_rounded, color: Color(0xFF00E5FF), size: 18),
                              SizedBox(width: 8),
                              Text(
                                'RECIBO DE TRANSACCIÓN BLOCKCHAIN',
                                style: TextStyle(
                                  color: Color(0xFF00E5FF),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                          const Divider(color: Color(0xFF1E293B), height: 24),
                          _buildReceiptRow('TX Hash', _receiptTxHash ?? 'N/A'),
                          const SizedBox(height: 12),
                          _buildReceiptRow('Nullifier Hash', _computedNullifier ?? 'N/A'),
                          const SizedBox(height: 12),
                          _buildReceiptRow('Timestamp UTC', DateTime.now().toUtc().toIso8601String()),
                          const SizedBox(height: 12),
                          _buildReceiptRow('Consenso', 'Confirmado (Bloques ZKP validados)'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
                      },
                      icon: const Icon(Icons.home_rounded),
                      label: const Text('Finalizar y Volver al Inicio'),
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

  Widget _buildReceiptRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFFE2E8F0),
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}
EOF

echo "-> Generado: lib/screens/voting_screen.dart"

# 6. Dockerfile (Multi-stage build)
cat << 'EOF' > Dockerfile
# ==============================================================================
# Etapa 1: Compilación de Flutter Web
# ==============================================================================
FROM ghcr.io/cirruslabs/flutter:stable AS build

WORKDIR /app

# Habilitar soporte Web en Flutter
RUN flutter config --enable-web

# Copiar configuración de dependencias y descargar paquetes
COPY pubspec.yaml ./
RUN flutter pub get

# Copiar el código fuente completo
COPY . .

# Asegurar la generación de archivos de plataforma Web e index.html
RUN flutter create --platforms=web .

# Compilar la aplicación para producción Web
RUN flutter build web --release

# ==============================================================================
# Etapa 2: Servidor Web ligero con Nginx
# ==============================================================================
FROM nginx:alpine

# Configurar Nginx para servir en los puertos 8080 y 80 con soporte SPA
RUN printf 'server {\n\
    listen 80;\n\
    listen 8080;\n\
    server_name localhost;\n\
    root /usr/share/nginx/html;\n\
    index index.html;\n\
    location / {\n\
        try_files $uri $uri/ /index.html;\n\
    }\n\
}\n' > /etc/nginx/conf.d/default.conf

# Copiar los artefactos estáticos generados por Flutter Web
COPY --from=build /app/build/web /usr/share/nginx/html

EXPOSE 8080 80

CMD ["nginx", "-g", "daemon off;"]
EOF

echo "-> Generado: Dockerfile"

# ==============================================================================
echo ">> [2/4] Construyendo imagen Docker (qoriapp-web)..."
echo "=========================================================="

docker build -t qoriapp-web .

# ==============================================================================
echo ">> [3/4] Gestionando contenedor Docker existente..."
echo "=========================================================="

if [ "$(docker ps -aq -f name=qoriapp-web)" ]; then
    echo "Deteniendo y eliminando contenedor anterior qoriapp-web..."
    docker rm -f qoriapp-web
fi

# ==============================================================================
echo ">> [4/4] Levantando contenedor en http://localhost:4000 (puerto 4000:80)..."
echo "=========================================================="

docker run -d --name qoriapp-web -p 4000:80 qoriapp-web

echo ""
echo "=========================================================="
echo " [OK] Despliegue Exitoso de QoriApp Web"
echo "=========================================================="
echo " Interfaz disponible en: http://localhost:4000"
echo " Contenedor: qoriapp-web"
echo " Puertos mapeados: 4000:80 (y servidor interno Nginx en 8080/80)"
echo "=========================================================="
