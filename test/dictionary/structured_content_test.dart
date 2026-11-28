import 'package:flutter_test/flutter_test.dart';
import 'package:html/dom.dart' as dom;
import 'package:yuuna/dictionary.dart';

/// The HTML of [content], as the definition renderer receives it.
String html(Object content) {
  final body = dom.Element.tag('body')
    ..append(StructuredContent.processContent(content)!.toNode());
  return body.innerHtml;
}

void main() {
  group('StructuredContent.toNode', () {
    test('puts list items directly in their list', () {
      expect(
        html({
          'tag': 'ul',
          'content': [
            {'tag': 'li', 'content': 'a'},
            {'tag': 'li', 'content': 'b'},
          ],
        }),
        '<ul><li>a</li><li>b</li></ul>',
      );
    });

    test('puts a ruby reading directly in its ruby', () {
      expect(
        html({
          'tag': 'ruby',
          'content': [
            '漢字',
            {'tag': 'rt', 'content': 'かんじ'},
          ],
        }),
        '<ruby>漢字<rt>かんじ</rt></ruby>',
      );
    });

    test('adds no element around top-level content', () {
      expect(
        html([
          'a',
          {'tag': 'br'},
          'b',
        ]),
        'a<br>b',
      );
    });
  });
}
