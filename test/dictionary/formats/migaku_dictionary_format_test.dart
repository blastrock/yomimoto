import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:yuuna/dictionary.dart';

void main() {
  late Directory root;
  late Directory resources;
  late ReceivePort port;

  setUp(() {
    root = Directory.systemTemp.createTempSync('migaku_format_test');
    resources = Directory(p.join(root.path, 'resources'))..createSync();
    port = ReceivePort();
  });

  tearDown(() {
    port.close();
    root.deleteSync(recursive: true);
  });

  /// Write an archive holding [files] (name to contents) and return its
  /// path.
  String writeZip(Map<String, String> files) {
    Archive zip = Archive();
    for (MapEntry<String, String> file in files.entries) {
      zip.addFile(ArchiveFile.bytes(file.key, utf8.encode(file.value)));
    }
    String path = p.join(root.path, 'd.zip');
    File(path).writeAsBytesSync(ZipEncoder().encodeBytes(zip));
    return path;
  }

  PrepareDirectoryParams params(String path) => PrepareDirectoryParams(
        file: File(path),
        resourceDirectory: resources,
        dictionaryFormat: MigakuFormat.instance,
        sendPort: port.sendPort,
        databasePath: '',
      );

  test('extracts the files of the archive', () {
    extractMigakuArchive(params(writeZip({'bank.json': '[]'})));

    expect(File(p.join(resources.path, 'bank.json')).readAsStringSync(),
        '[]');
  });

  test('writes nothing outside the directory', () {
    String path = writeZip({'../evil.json': '[]', 'bank.json': '[]'});

    // Refusing the entry and failing are both acceptable.
    try {
      extractMigakuArchive(params(path));
    } on ArchiveException {
      // Refused.
    }

    expect(File(p.join(root.path, 'evil.json')).existsSync(), isFalse);
  });

  test('a damaged entry fails', () {
    String path = p.join(root.path, 'd.zip');
    writeStoredZip(path, {'bank.json': '["ENTRY-MARKER"]'});
    damage(path, 'ENTRY-MARKER');

    expect(() => extractMigakuArchive(params(path)),
        throwsA(isA<ArchiveException>()));
  });

  test('a truncated archive fails', () {
    String path = writeZip({'bank.json': '[]'});
    Uint8List bytes = File(path).readAsBytesSync();
    File(path).writeAsBytesSync(bytes.sublist(0, bytes.length - 22));

    expect(() => extractMigakuArchive(params(path)),
        throwsA(isA<ArchiveException>()));
  });
}

/// Write an archive at [path] holding [files] (name to contents), stored
/// without compression so that their bytes appear as they are in the file.
void writeStoredZip(String path, Map<String, String> files) {
  Archive zip = Archive();
  for (MapEntry<String, String> file in files.entries) {
    zip.addFile(ArchiveFile.bytes(file.key, utf8.encode(file.value))
      ..compression = CompressionType.none);
  }
  File(path).writeAsBytesSync(ZipEncoder().encodeBytes(zip));
}

/// Damage the archive at [path] as a bad disk or download would: change one
/// byte of the entry data where [marker] is, leaving the zip structure intact.
void damage(String path, String marker) {
  Uint8List bytes = File(path).readAsBytesSync();
  List<int> needle = utf8.encode(marker);
  for (int i = 0; i + needle.length <= bytes.length; i++) {
    int j = 0;
    while (j < needle.length && bytes[i + j] == needle[j]) {
      j++;
    }
    if (j == needle.length) {
      bytes[i]++;
      File(path).writeAsBytesSync(bytes);
      return;
    }
  }
  throw StateError('$marker is not in $path');
}
