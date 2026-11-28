import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:path/path.dart' as path;
import 'package:sqlite3/sqlite3.dart' show Database;
import 'package:yuuna/database.dart';
import 'package:yuuna/dictionary.dart';
import 'package:yuuna/utils.dart';

/// A dictionary format for archives following the latest Yomichan bank schema.
/// Example dictionaries for this format may be downloaded from the Yomichan
/// website.
///
/// Details on the format can be found here:
/// https://github.com/FooSoft/yomichan/blob/master/ext/data/schemas/dictionary-term-bank-v3-schema.json
class YomichanFormat extends DictionaryFormat {
  /// Define a format with the given metadata that has its behaviour for
  /// import, search and display defined with a set of top-level helper methods.
  YomichanFormat._privateConstructor()
      : super(
          uniqueKey: 'yomichan',
          name: 'Yomichan Dictionary',
          icon: Icons.auto_stories_rounded,
          allowedExtensions: const ['zip'],
          fileType: FileType.custom,
          prepareDirectory: prepareDirectoryYomichanFormat,
          prepareName: prepareNameYomichanFormat,
          importData: importDataYomichanFormat,
        );

  /// Get the singleton instance of this dictionary format.
  static YomichanFormat get instance => _instance;

  static final YomichanFormat _instance = YomichanFormat._privateConstructor();

  /// If true, uses the [customDefinitionWidget] instead.
  @override
  bool shouldUseCustomDefinitionWidget(String definition) {
    try {
      jsonDecode(definition);
      return true;
    } catch (e) {
      return false;
    }
  }

  @override
  String getCustomDefinitionText(String meaning) {
    final node =
        StructuredContent.processContent(jsonDecode(meaning))?.toNode();
    if (node == null) {
      return '';
    }

    final document = dom.Document.html('');
    document.body?.append(node);
    for (final item in document.querySelectorAll('li')) {
      final marker = StructuredContentStyle.listMarkerText(
          _listStyleTypeOf(item), _positionInList(item));
      final text = item.text;
      item.text = marker.isEmpty ? text : '$marker $text';
    }
    final html = document.body?.innerHtml ?? '';

    // Parsed again so that text is placed as an HTML parser places it, inside
    // tables included.
    return _textNodes(html_parser.parse(html))
        .map((textNode) => textNode.data)
        .where((text) => text.isNotEmpty)
        .join('\n');
  }

  /// The `list-style-type` of the nearest list around [item], `square` when
  /// it has none.
  static String _listStyleTypeOf(dom.Element item) {
    dom.Element? list = item.parent;
    while (list != null && list.localName != 'ul' && list.localName != 'ol') {
      list = list.parent;
    }

    final declarations = (list?.attributes['style'] ?? '').split(';');
    for (final declaration in declarations) {
      final parts = declaration.split(':');
      if (parts.length == 2 && parts.first.trim() == 'list-style-type') {
        return parts.last.trim();
      }
    }

    return 'square';
  }

  /// The position of [item] among the items of its list, counted from 1.
  static int _positionInList(dom.Element item) {
    final siblings = item.parent?.children ?? [item];
    return siblings
            .where((sibling) => sibling.localName == 'li')
            .toList()
            .indexOf(item) +
        1;
  }

  /// The text nodes under [node], in document order.
  static Iterable<dom.Text> _textNodes(dom.Node node) sync* {
    for (final child in node.nodes) {
      if (child is dom.Text) {
        yield child;
      } else {
        yield* _textNodes(child);
      }
    }
  }
}

/// Extracts the archive's resources in an isolate of its own, through
/// `compute`: call it from the main isolate, not from inside `compute`. See
/// [DictionaryFormat] for details.
Future<void> prepareDirectoryYomichanFormat(
        PrepareDirectoryParams params) =>
    compute(extractYomichanResources, params);

/// Reads the dictionary's name in an isolate of its own, through `compute`:
/// call it from the main isolate, not from inside `compute`. See
/// [DictionaryFormat] for details.
Future<String> prepareNameYomichanFormat(PrepareDirectoryParams params) =>
    compute(readYomichanTitle, params.file.path);

/// Whether [entryName] is a JSON bank file at the root of the archive that the
/// import does not read, such as `kanji_meta_bank_1.json`.
bool _isRootBankFile(String entryName) =>
    !entryName.contains('/') &&
    entryName.contains('_bank_') &&
    entryName.endsWith('.json');

/// Where to extract the archive entry [entryName] below [resourceDirectory],
/// or null if it must not be extracted: the index and the bank files at the
/// root (read from the archive itself, or not read at all) are not resources,
/// directories are created as needed, and a name that is absolute or leads
/// outside [resourceDirectory] is refused.
String? yomichanResourcePath(String resourceDirectory, String entryName) {
  if (entryName == 'index.json' ||
      entryName.endsWith('/') ||
      isYomichanBank(entryName) ||
      _isRootBankFile(entryName)) {
    return null;
  }
  String target = path.join(resourceDirectory, entryName);
  if (path.isAbsolute(entryName) ||
      !path.isWithin(resourceDirectory, target)) {
    return null;
  }
  return target;
}

/// Top-level function for use in compute. Reads the trimmed title from the
/// `index.json` of the archive at [archivePath].
String readYomichanTitle(String archivePath) {
  return readZipArchive(archivePath, (archive) {
    ArchiveFile? index = archive.find('index.json');
    if (index == null) {
      throw const FormatException('The archive has no index.json');
    }
    Map<String, dynamic> json = jsonDecode(utf8.decode(index.readBytes()!));
    return (json['title'] as String).trim();
  });
}

/// Top-level function for use in compute. Extracts the files of the archive
/// that are not read from it directly (see [yomichanResourcePath]), which are
/// the resources definitions refer to, such as images and stylesheets.
void extractYomichanResources(PrepareDirectoryParams params) {
  readZipArchive(params.file.path, (archive) {
    int n = 0;
    for (ArchiveFile entry in archive.files) {
      if (!entry.isFile) {
        continue;
      }
      String? target =
          yomichanResourcePath(params.resourceDirectory.path, entry.name);
      if (target == null) {
        continue;
      }
      File(target).parent.createSync(recursive: true);
      // Streamed to the file: the entry keeps no copy of its contents.
      OutputFileStream output = OutputFileStream(target);
      try {
        entry.writeContent(output);
      } finally {
        output.closeSync();
      }
      n++;
      params.send(t.import_extract_count(n: n));
    }
  });
}

/// The bank files of [archive] (see [isYomichanBank]). Reading a bank frees
/// the decompressed bytes its entry keeps, so that only the bank being
/// imported is held in memory.
List<YomichanBank> yomichanBanksOf(Archive archive) {
  return [
    for (ArchiveFile entry in archive.files)
      if (entry.isFile && isYomichanBank(entry.name))
        (
          name: entry.name,
          size: entry.size,
          read: () {
            Uint8List bytes = entry.readBytes()!;
            entry.clear();
            return bytes;
          },
        ),
  ];
}

/// Top-level function for use in compute. See [DictionaryFormat] for details.
void importDataYomichanFormat({
  required PrepareDictionaryParams params,
  required Database database,
  required int dictionaryId,
}) {
  readZipArchive(params.file.path, (archive) {
    importYomichanBanks(
      database: database,
      dictionaryId: dictionaryId,
      banks: yomichanBanksOf(archive),
      onProgress: params.send,
    );
  });
}
