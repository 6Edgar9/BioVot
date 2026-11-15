// ==============================================================================
// qori_proof_ffi.dart
// Binding Dart FFI para el Núcleo Criptográfico Nativo QoriProof (C++)
// Implementa el Patrón "Caller-Allocated Buffer" (Zero-Allocation Bridge)
// ==============================================================================

import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

/// Firma nativa de C en libqoriproof.so:
/// void encrypt_vote_ffi(
///     const char* vote_str,
///     const char* pub_n_str,
///     const char* pub_g_str,
///     char* out_buffer,
///     int max_len
/// );
typedef EncryptVoteNative = Void Function(
  Pointer<Utf8> voteStr,
  Pointer<Utf8> pubNStr,
  Pointer<Utf8> pubGStr,
  Pointer<Utf8> outBuffer,
  Int32 maxLen,
);

/// Firma Dart para invocar la función nativa C++
typedef EncryptVoteDart = void Function(
  Pointer<Utf8> voteStr,
  Pointer<Utf8> pubNStr,
  Pointer<Utf8> pubGStr,
  Pointer<Utf8> outBuffer,
  int maxLen,
);

class QoriProofFFI {
  static DynamicLibrary? _dylib;
  static EncryptVoteDart? _encryptVoteFunction;

  /// Carga la biblioteca compartida dinámica buscando en rutas estándar
  static DynamicLibrary _loadLibrary() {
    if (_dylib != null) return _dylib!;

    final candidatePaths = [
      'libqoriproof.so',
      './libqoriproof.so',
      './linux/libqoriproof.so',
      '../QoriProof/libqoriproof.so',
      'QoriProof/libqoriproof.so',
      '/usr/local/lib/libqoriproof.so',
      '/app/linux/libqoriproof.so',
      '/app/libqoriproof.so',
      'libqoriproof.dll',
      './libqoriproof.dll',
    ];

    for (final path in candidatePaths) {
      if (File(path).existsSync()) {
        try {
          _dylib = DynamicLibrary.open(path);
          return _dylib!;
        } catch (_) {}
      }
    }

    // Intento con el nombre por defecto en las rutas del sistema
    try {
      _dylib = DynamicLibrary.open('libqoriproof.so');
      return _dylib!;
    } catch (e) {
      try {
        _dylib = DynamicLibrary.process();
        return _dylib!;
      } catch (_) {
        throw UnsupportedError(
          'No se pudo cargar la librería compartida libqoriproof.so: $e',
        );
      }
    }
  }

  /// Obtiene la referencia enlazada a la función nativa
  static EncryptVoteDart get _encryptVote {
    if (_encryptVoteFunction != null) return _encryptVoteFunction!;
    final lib = _loadLibrary();
    _encryptVoteFunction = lib
        .lookup<NativeFunction<EncryptVoteNative>>('encrypt_vote_ffi')
        .asFunction<EncryptVoteDart>();
    return _encryptVoteFunction!;
  }

  /// Cifra un voto binario mediante el esquema criptográfico de Paillier en C++.
  /// 
  /// Parámetros:
  /// - [vote]: Cadena representativa del voto plaintext ("0" o "1").
  /// - [pubN]: Módulo público Paillier N (decimal de alta precisión, ej. 120 dígitos).
  /// - [pubG]: Generador público g in Z*_{N^2} (comúnmente N + 1).
  /// - [maxBufferSize]: Capacidad límite del buffer pre-asignado (default 8192 bytes).
  /// 
  /// Retorna un JSON String: `{"ciphertext": "...", "zkp": "..."}`.
  /// 
  /// Gestión de Memoria (Zero-Allocation Bridge):
  /// - Reserva memoria en el heap nativo mediante calloc.
  /// - Pasa el puntero preasignado a C++, evitando que C++ asigne memoria dinámica no rastreable.
  /// - Decodifica la respuesta a String en Dart.
  /// - Libera de inmediato todos los punteros nativos en la cláusula `finally` para evitar fugas.
  static String encryptVote(
    String vote,
    String pubN,
    String pubG, {
    int maxBufferSize = 8192,
  }) {
    // 1. Asignar punteros nativos UTF-8 en el heap
    final Pointer<Utf8> votePtr = vote.toNativeUtf8();
    final Pointer<Utf8> pubNPtr = pubN.toNativeUtf8();
    final Pointer<Utf8> pubGPtr = pubG.toNativeUtf8();

    // 2. Pre-asignar el buffer receptor para el resultado (Caller-Allocated Buffer)
    final Pointer<Utf8> outBufferPtr = calloc<Uint8>(maxBufferSize).cast<Utf8>();

    try {
      // 3. Ejecutar la función criptográfica nativa C++
      _encryptVote(votePtr, pubNPtr, pubGPtr, outBufferPtr, maxBufferSize);

      // 4. Leer el string nulo-terminado desde el buffer nativo
      final jsonResult = outBufferPtr.toDartString();
      return jsonResult;
    } finally {
      // 5. Liberar estrictamente toda la memoria nativa asignada (Previene Memory Leaks)
      calloc.free(votePtr);
      calloc.free(pubNPtr);
      calloc.free(pubGPtr);
      calloc.free(outBufferPtr);
    }
  }
}
