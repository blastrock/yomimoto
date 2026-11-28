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

  test('a truncated archive fails', () {
    String path = writeZip({'bank.json': '[]'});
    Uint8List bytes = File(path).readAsBytesSync();
    File(path).writeAsBytesSync(bytes.sublist(0, bytes.length - 22));

    expect(() => extractMigakuArchive(params(path)),
        throwsA(isA<ArchiveException>()));
  });
}
