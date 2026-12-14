import 'dart:math';

final Random _syncRandom = Random.secure();

/// Generates an RFC 4122 version 4 UUID string for cross-device cloud sync.
String generateSyncUuid() {
  final bytes = List<int>.generate(16, (_) => _syncRandom.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;

  String hex(int byte) => byte.toRadixString(16).padLeft(2, '0');
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    if (i == 4 || i == 6 || i == 8 || i == 10) buffer.write('-');
    buffer.write(hex(bytes[i]));
  }
  return buffer.toString();
}
