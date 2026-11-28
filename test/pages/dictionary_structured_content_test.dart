import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:yuuna/pages.dart';

Future<void> pumpDefinition(
  WidgetTester tester,
  String html, {
  double fontSize = 16,
  void Function(String)? onSearch,
  bool settle = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Material(
        child: SingleChildScrollView(
          child: DictionaryHtml(
            html: html,
            textStyle: TextStyle(fontSize: fontSize, color: Colors.green),
            linkColor: Colors.black,
            onSearch: onSearch ?? (_) {},
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  }
}

Iterable<TextSpan> textSpans(InlineSpan span) sync* {
  if (span is TextSpan) {
    yield span;
    for (InlineSpan child in span.children ?? const <InlineSpan>[]) {
      yield* textSpans(child);
    }
  }
}

TextStyle renderedStyle(WidgetTester tester, String text) {
  return tester
      .widgetList<RichText>(find.byType(RichText))
      .expand((richText) => textSpans(richText.text))
      .firstWhere((span) => span.text == text)
      .style!;
}

bool rendersText(WidgetTester tester, String text) {
  return tester
      .widgetList<RichText>(find.byType(RichText))
      .any((richText) => richText.text.toPlainText().contains(text));
}

String? linkQuery(String html) {
  final body = html_parser.parse(html).body!;
  normaliseDictionaryLinks(body);
  final href = body.querySelector('a')!.attributes['href']!;
  return Uri.parse(href).queryParameters['query'];
}

void main() {
  for (String html in [
    '<a href="?query=語">語</a>',
    '<a href="?query=語"><span>語</span></a>',
    '<span><a href="?query=語"><span lang="ja"><span>語</span></span></a></span>',
    '<a href="https://example.com">語</a>',
  ]) {
    testWidgets('a link is black and underlined: $html', (tester) async {
      await pumpDefinition(tester, html);
      expect(renderedStyle(tester, '語').decoration, TextDecoration.underline);
      expect(renderedStyle(tester, '語').color, Colors.black);
    });
  }

  testWidgets('other text is not underlined', (tester) async {
    await pumpDefinition(tester, '<span>語</span>');
    expect(
      renderedStyle(tester, '語').decoration,
      isNot(TextDecoration.underline),
    );
    expect(renderedStyle(tester, '語').color, Colors.green);
  });

  testWidgets('a medium font size is the dictionary font size',
      (tester) async {
    await pumpDefinition(
      tester,
      '<span style="font-size:medium;">語</span>',
      fontSize: 20,
    );
    expect(renderedStyle(tester, '語').fontSize, 20);
  });

  testWidgets('a table with spanning cells renders', (tester) async {
    await pumpDefinition(
      tester,
      [
        '<table><tr><td colspan="2">横</td></tr>',
        '<tr><td rowSpan="2">縦</td><td>a</td></tr><tr><td>b</td></tr></table>',
      ].join(),
    );
    expect(tester.takeException(), isNull);
    expect(rendersText(tester, '横'), isTrue);
    expect(rendersText(tester, '縦'), isTrue);
  });

  testWidgets('a ruby renders its base and its reading', (tester) async {
    await pumpDefinition(tester, '<ruby>漢字<rt>かんじ</rt></ruby>');
    expect(tester.takeException(), isNull);
    expect(rendersText(tester, '漢字'), isTrue);
    expect(rendersText(tester, 'かんじ'), isTrue);
  });

  testWidgets('a list marker is drawn on screen', (tester) async {
    await pumpDefinition(
      tester,
      '<ul style="list-style-type:katakana;"><li>a</li></ul>',
    );
    final marker = find.byWidgetPredicate((widget) =>
        widget is RichText && widget.text.toPlainText() == 'ア、');
    expect(marker, findsOneWidget);
    expect(tester.getRect(marker).left, greaterThanOrEqualTo(0));
  });

  testWidgets('a long definition renders at once', (tester) async {
    await pumpDefinition(
      tester,
      List.filled(600, '<span style="font-size:medium;">語</span>').join(),
      settle: false,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(rendersText(tester, '語'), isTrue);
  });

  testWidgets('tapping a link searches its query', (tester) async {
    String? searched;
    await pumpDefinition(
      tester,
      '<a href="?query=%E8%A6%8B%E3%82%8B">→見る</a>',
      onSearch: (term) => searched = term,
    );
    await tester.tapOnText(find.textRange.ofSubstring('見る'));
    expect(searched, '見る');
  });

  group('normaliseDictionaryLinks', () {
    test('searches the query of an internal link', () {
      expect(linkQuery('<a href="?query=見る&wildcards=off">→見る</a>'), '見る');
    });

    test('searches the text of an external link', () {
      expect(linkQuery('<a href="https://example.com">外部</a>'), '外部');
    });

    test('decodes an encoded query', () {
      expect(linkQuery('<a href="?query=%E8%AA%9E">x</a>'), '語');
    });

    test('searches the text of a link with a malformed query', () {
      expect(linkQuery('<a href="?query=%FF">語</a>'), '語');
    });

    test('searches the text of a link without a query', () {
      expect(linkQuery('<a href="?wildcards=off">語</a>'), '語');
    });
  });
}
