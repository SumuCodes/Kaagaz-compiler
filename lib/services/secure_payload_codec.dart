import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';

class SecurePayloadCodec {
  SecurePayloadCodec({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _keyName = 'kaagaz_compiler_master_key_v1';
  static const _prefix = 'enc:v1:';
  final FlutterSecureStorage _storage;
  final AesGcm _algorithm = AesGcm.with256bits();
  static List<int>? _testFallbackKey;

  Future<String> encrypt(String value) async {
    final key = await _secretKey();
    final box = await _algorithm.encrypt(utf8.encode(value), secretKey: key);
    return '$_prefix${base64Encode(<int>[...box.nonce, ...box.cipherText, ...box.mac.bytes])}';
  }

  Future<List<int>> encryptBytes(List<int> value) async =>
      utf8.encode(await encrypt(base64Encode(value)));

  Future<List<int>> decryptBytes(List<int> value) async =>
      base64Decode(await decrypt(utf8.decode(value)));

  Future<String> decrypt(String value) async {
    if (!value.startsWith(_prefix)) return value;
    final bytes = base64Decode(value.substring(_prefix.length));
    if (bytes.length < 12 + 16) {
      throw const FormatException('Encrypted data is invalid.');
    }
    final secretBox = SecretBox(
      bytes.sublist(12, bytes.length - 16),
      nonce: bytes.sublist(0, 12),
      mac: Mac(bytes.sublist(bytes.length - 16)),
    );
    final clear = await _algorithm.decrypt(
      secretBox,
      secretKey: await _secretKey(),
    );
    return utf8.decode(clear);
  }

  Future<SecretKey> _secretKey() async {
    String? encoded;
    try {
      encoded = await _storage.read(key: _keyName);
    } on MissingPluginException {
      final bytes = _testFallbackKey ??= await _newKeyBytes();
      return SecretKey(bytes);
    }
    if (encoded != null && encoded.isNotEmpty) {
      return SecretKey(base64Decode(encoded));
    }
    final bytes = await _newKeyBytes();
    try {
      await _storage.write(key: _keyName, value: base64Encode(bytes));
    } on MissingPluginException {
      _testFallbackKey = bytes;
    }
    return SecretKey(bytes);
  }

  Future<List<int>> _newKeyBytes() async =>
      (await _algorithm.newSecretKey()).extractBytes();
}
