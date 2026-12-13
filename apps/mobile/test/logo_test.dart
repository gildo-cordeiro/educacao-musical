import 'dart:typed_data';

import 'package:escola_musica/domain/logo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('recognizes PNG, JPEG and WebP by their first bytes', () {
    expect(logoContentType(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1])), 'image/png');
    expect(logoContentType(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])), 'image/jpeg');
    expect(
      logoContentType(Uint8List.fromList([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits])),
      'image/webp',
    );
  });

  test('refuses anything else, including an empty file', () {
    expect(logoContentType(Uint8List(0)), isNull);
    expect(logoContentType(Uint8List.fromList('GIF89a'.codeUnits)), isNull);
    expect(logoContentType(Uint8List.fromList([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WAVE'.codeUnits])), isNull);
  });
}
