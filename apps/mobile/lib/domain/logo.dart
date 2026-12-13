import 'dart:typed_data';

const maxLogoBytes = 256 * 1024;

String? logoContentType(Uint8List bytes) {
  bool starts(List<int> prefix) =>
      bytes.length >= prefix.length && List.generate(prefix.length, (i) => bytes[i] == prefix[i]).every((same) => same);
  if (starts([0x89, 0x50, 0x4E, 0x47])) return 'image/png';
  if (starts([0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (starts([0x52, 0x49, 0x46, 0x46]) && bytes.length >= 12 && String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
    return 'image/webp';
  }
  return null;
}
