import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yuuna/dictionary.dart';

void main() {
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
