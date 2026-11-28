import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:yuuna/database.dart';
import 'package:yuuna/dictionary.dart';

import '../../database/test_database.dart';

void main() {
  group('reading the archive', () {
    late Directory root;
    late Directory resources;
    late ReceivePort port;

    setUp(() {
      root = Directory.systemTemp.createTempSync('yomichan_format_test');
      resources = Directory(p.join(root.path, 'resources'))..createSync();
      port = ReceivePort();
    });

    tearDown(() {
      port.close();
      root.deleteSync(recursive: true);
    });

    /// Write an archive holding [files] (name to contents; null for a
    /// directory entry) and return its path.
    String writeZip(Map<String, List<int>?> files) {
      Archive zip = Archive();
      for (MapEntry<String, List<int>?> file in files.entries) {
        List<int>? contents = file.value;
        zip.addFile(contents == null
            ? ArchiveFile.directory(file.key)
            : ArchiveFile.bytes(file.key, contents));
      }
      String path = p.join(root.path, 'd.zip');
      File(path).writeAsBytesSync(ZipEncoder().encodeBytes(zip));
      return path;
    }

    String index = '{"title": "  JMdict  ", "format": 3, "revision": "1"}';
    String termBank = '[["猫","ねこ","","",0,["cat"],1,""]]';

    PrepareDirectoryParams directoryParams(String path) =>
        PrepareDirectoryParams(
          file: File(path),
          resourceDirectory: resources,
          dictionaryFormat: YomichanFormat.instance,
          sendPort: port.sendPort,
          databasePath: '',
        );

    test('readYomichanTitle returns the trimmed title', () {
      String path = writeZip({'index.json': utf8.encode(index)});

      expect(readYomichanTitle(path), 'JMdict');
    });

    test('readYomichanTitle fails on a file that is not a zip', () {
      String path = p.join(root.path, 'd.zip');
      File(path).writeAsStringSync('not a zip');

      expect(() => readYomichanTitle(path), throwsA(anything));
    });

    test('extractYomichanResources writes the resources and nothing else', () {
      String path = writeZip({
        'index.json': utf8.encode(index),
        'term_bank_1.json': utf8.encode(termBank),
        'kanji_meta_bank_1.json': utf8.encode('[]'),
        'img/': null,
        'img/a.png': [1, 2, 3],
        'sub/term_bank_1.json': utf8.encode('[]'),
      });

      extractYomichanResources(directoryParams(path));

      List<String> written = [
        for (FileSystemEntity entity in resources.listSync(recursive: true))
          if (entity is File) p.relative(entity.path, from: resources.path),
      ]..sort();
      expect(written, ['img/a.png', 'sub/term_bank_1.json']);
      expect(File(p.join(resources.path, 'img', 'a.png')).readAsBytesSync(),
          [1, 2, 3]);
    });

    Future<TestDatabase> importArchiveInto(String path) async {
      TestDatabase database = await openTestDatabase();
      addTearDown(database.db.close);
      ReceivePort alerts = ReceivePort();
      addTearDown(alerts.close);
      importDataYomichanFormat(
        params: PrepareDictionaryParams(
          dictionaryName: 'JMdict',
          dictionaryFormat: YomichanFormat.instance,
          file: File(path),
          resourceDirectory: resources,
          alertSendPort: alerts.sendPort,
          sendPort: port.sendPort,
          databasePath: '',
        ),
        database: database.raw,
        dictionaryId: insertTestDictionary(database.raw, 'JMdict'),
      );
      return database;
    }

    test('importDataYomichanFormat imports the banks of the archive',
        () async {
      String path = writeZip({
        'index.json': utf8.encode(index),
        'term_bank_1.json': utf8.encode(termBank),
      });

      TestDatabase database = await importArchiveInto(path);

      expect(countRows(database.raw, 'heading'), 1);
      expect(countRows(database.raw, 'entry'), 1);
    });

    test('yomichanBanksOf frees each bank once read', () {
      Map<String, String> banks = {
        'term_bank_1.json': termBank,
        'tag_bank_1.json': '[]',
      };
      Archive archive = ZipDecoder().decodeBytes(ZipEncoder().encodeBytes(
          Archive()
            ..addFile(ArchiveFile.bytes('index.json', utf8.encode(index)))
            ..addFile(ArchiveFile.bytes(
                'term_bank_1.json', utf8.encode(banks['term_bank_1.json']!)))
            ..addFile(ArchiveFile.bytes(
                'tag_bank_1.json', utf8.encode(banks['tag_bank_1.json']!)))));

      List<YomichanBank> read = yomichanBanksOf(archive);

      expect(read.map((bank) => bank.name).toSet(), banks.keys.toSet());
      for (YomichanBank bank in read) {
        expect(utf8.decode(bank.read()), banks[bank.name]);
        expect(archive.find(bank.name)!.rawContent, isNull,
            reason: bank.name);
      }
    });

    test('a damaged bank fails the import', () {
      String path = p.join(root.path, 'd.zip');
      writeStoredZip(path, {
        'index.json': index,
        'term_bank_1.json': '[["猫","ねこ","","",0,["BANK-MARKER"],1,""]]',
      });
      // Still valid JSON once damaged: only the checksum can tell.
      damage(path, 'BANK-MARKER');

      expect(importArchiveInto(path), throwsA(isA<ArchiveException>()));
    });

    test('a truncated archive fails the import', () {
      String path = writeZip({
        'index.json': utf8.encode(index),
        'term_bank_1.json': utf8.encode(termBank),
      });
      Uint8List bytes = File(path).readAsBytesSync();
      File(path).writeAsBytesSync(bytes.sublist(0, bytes.length - 22));

      expect(importArchiveInto(path), throwsA(isA<ArchiveException>()));
    });
  });

  group('yomichanResourcePath', () {
    const String dir = '/res';

    test('extracts images and other files, subdirectories included', () {
      expect(yomichanResourcePath(dir, 'img/a.png'), '/res/img/a.png');
      expect(yomichanResourcePath(dir, 'styles.css'), '/res/styles.css');
      expect(yomichanResourcePath(dir, 'sub/term_bank_1.json'),
          '/res/sub/term_bank_1.json');
      expect(yomichanResourcePath(dir, 'sub/kanji_meta_bank_1.json'),
          '/res/sub/kanji_meta_bank_1.json');
    });

    test('skips the index, root bank files and directories', () {
      for (String name in [
        'index.json',
        'term_bank_1.json',
        'tag_bank_1.json',
        'kanji_bank_2.json',
        'term_meta_bank_1.json',
        'kanji_meta_bank_1.json',
        'tag_bank_extra.json',
        'img/',
      ]) {
        expect(yomichanResourcePath(dir, name), isNull, reason: name);
      }
    });

    test('never extracts outside the directory', () {
      for (String name in ['../evil.png', 'img/../../evil.png', '/etc/evil']) {
        expect(yomichanResourcePath(dir, name), isNull, reason: name);
      }
    });
  });

  group('getCustomDefinitionText', () {
    String cardText(Object content) => YomichanFormat.instance
        .getCustomDefinitionText(jsonEncode(content));

    Map<String, Object> list(String tag, Map<String, Object>? style,
            List<Object> items) =>
        {
          'tag': tag,
          'style': ?style,
          'content': [
            for (Object item in items) {'tag': 'li', 'content': item},
          ],
        };

    test('keeps a plain string', () {
      expect(cardText('語'), '語');
    });

    test('puts each text node on its own line', () {
      expect(
        cardText([
          {'tag': 'span', 'content': 'a'},
          {'tag': 'br'},
          'b',
        ]),
        'a\nb',
      );
    });

    test('puts a ruby reading on the line after its base', () {
      expect(
        cardText({
          'tag': 'ruby',
          'content': [
            '漢字',
            {'tag': 'rt', 'content': 'かんじ'},
          ],
        }),
        '漢字\nかんじ',
      );
    });

    test('keeps the cells of a table', () {
      expect(
        cardText({
          'tag': 'table',
          'content': {
            'tag': 'tr',
            'content': [
              {'tag': 'td', 'content': 'x'},
              {'tag': 'td', 'content': 'y'},
            ],
          },
        }),
        'x\ny',
      );
    });

    test('marks the items of a square list', () {
      expect(cardText(list('ul', {'listStyleType': 'square'}, ['a', 'b'])),
          '▪  a\n▪  b');
    });

    test('marks the items of a circle list', () {
      expect(cardText(list('ul', {'listStyleType': 'circle'}, ['a', 'b'])),
          '◦  a\n◦  b');
    });

    test('marks a list styled without a list style type as square', () {
      expect(cardText(list('ul', {'fontWeight': 'bold'}, ['a', 'b'])),
          '▪  a\n▪  b');
    });

    test('flattens a list nested in an item into the item', () {
      expect(
        cardText(list('ul', {
          'listStyleType': 'square',
        }, [
          [
            'a',
            list('ul', {'listStyleType': 'square'}, ['b']),
          ],
        ])),
        '▪  ab',
      );
    });

    test('numbers the items of a decimal list by position', () {
      expect(
          cardText(list('ul', {'listStyleType': 'decimal'}, ['a', 'b', 'c'])),
          '1. a\n2. b\n3. c');
    });

    test('numbers the items of a katakana list by position', () {
      expect(cardText(list('ul', {'listStyleType': 'katakana'}, ['a', 'b'])),
          'ア、 a\nイ、 b');
    });

    test('leaves the items of a list styled none unmarked', () {
      expect(cardText(list('ul', {'listStyleType': 'none'}, ['a', 'b'])),
          'a\nb');
    });

    test('marks a list without a style as square', () {
      expect(cardText(list('ul', null, ['a'])), '▪  a');
    });

    test('marks an ordered list as square', () {
      expect(cardText(list('ol', null, ['a'])), '▪  a');
    });
  });

  group('StructuredContentStyle.toInlineStyle', () {
    test('keeps a list style type the renderer draws', () {
      expect(
          const StructuredContentStyle(listStyleType: 'katakana')
              .toInlineStyle(),
          contains('list-style-type:katakana;'));
    });

    test('turns an unknown list style type into square', () {
      expect(
          const StructuredContentStyle(listStyleType: 'bogus')
              .toInlineStyle(),
          contains('list-style-type:square;'));
    });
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
