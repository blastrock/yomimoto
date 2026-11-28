import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/dom.dart' as dom;
import 'package:path/path.dart' as path;
import 'package:yuuna/dictionary.dart';
import 'package:yuuna/models.dart';
import 'package:yuuna/preferences.dart';
import 'package:yuuna/utils.dart';

/// Provides and caches the processed HTML of a [DictionaryEntry] to improve
/// performance.
final dictionaryEntryHtmlProvider =
    Provider.family<String, DictionaryEntry>((ref, entry) {
  return entry.definitions
      .map((e) {
        try {
          final node =
              StructuredContent.processContent(jsonDecode(e))?.toNode();
          if (node == null) {
            return '';
          }

          final document = dom.Document.html('');
          document.body?.append(node);
          normaliseDictionaryLinks(document.body!);
          final html = document.body?.innerHtml ?? '';

          return html;
        } catch (_) {
          return e.replaceAll('\n', '<br>');
        }
      })
      .toList()
      .join('<br>');
});

/// Points every link under [root] at the term tapping it searches: the
/// `query` of an internal `?query=…` link, as Yomitan does, else the link's
/// text. The renderer only passes the URL of a tapped link, and only
/// underlines a link that has one.
void normaliseDictionaryLinks(dom.Element root) {
  for (final link in root.querySelectorAll('a')) {
    final href = link.attributes['href'] ?? '';
    String? query;
    if (href.startsWith('?')) {
      try {
        query = Uri.tryParse(href)?.queryParameters['query'];
      } on FormatException {
        // A malformed escape: the link's text is searched instead.
      }
    }

    link.attributes['href'] =
        Uri(queryParameters: {'query': query ?? link.text}).toString();
  }
}

/// Get the [Directory] used as a resource directory for a certain [Dictionary].
final dictionaryResourceDirectoryProvider =
    Provider.family<Directory, int>((ref, dictionaryId) {
  final appModel = ref.watch(appProvider);

  return Directory(
      path.join(appModel.dictionaryResourceDirectory.path, '$dictionaryId'));
});

/// HTML renderer for dictionary definitions.
class DictionaryHtmlWidget extends ConsumerWidget {
  /// Create an instance of this page.
  const DictionaryHtmlWidget({
    required this.entry,
    required this.onSearch,
    super.key,
  });

  /// Dictionary entry to be rendered.
  final DictionaryEntry entry;

  /// Action to be done upon selecting the search option.
  final Function(String) onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textColor = Theme.of(context).colorScheme.onSurface;
    final linkColor = Theme.of(context).appColors.dictionaryLink ??
        Theme.of(context).colorScheme.error;
    final dictionaryFontSize =
        ref.read(appProvider).preferences.get(Preferences.dictionaryFontSize);

    return DictionaryHtml(
      html: ref.watch(dictionaryEntryHtmlProvider(entry)),
      textStyle: TextStyle(fontSize: dictionaryFontSize, color: textColor),
      linkColor: linkColor,
      onSearch: onSearch,
      buildImage: (attributes) => JidoujishoDictionaryImage(
        entry: entry,
        attributes: attributes,
      ),
    );
  }
}

/// Renders the HTML of a definition, made by [dictionaryEntryHtmlProvider].
class DictionaryHtml extends StatelessWidget {
  /// Create an instance of this widget.
  const DictionaryHtml({
    required this.html,
    required this.textStyle,
    required this.linkColor,
    required this.onSearch,
    this.buildImage,
    super.key,
  });

  /// The HTML to render.
  final String html;

  /// The style of the text, whose colour also draws table borders.
  final TextStyle textStyle;

  /// The colour of links.
  final Color linkColor;

  /// Searches the term of a tapped link.
  final void Function(String) onSearch;

  /// Builds a `jidoujisho://` image from its element's attributes.
  final Widget Function(Map<Object, String> attributes)? buildImage;

  @override
  Widget build(BuildContext context) {
    return HtmlWidget(
      html,
      // Built at once: from 10,000 characters it would otherwise be built in
      // an isolate behind a spinner, each time the entry is built again.
      buildAsync: false,
      textStyle: textStyle,
      onTapUrl: (url) {
        onSearch.call(Uri.parse(url).queryParameters['query'] ?? '');
        return true;
      },
      customStylesBuilder: dictionaryCustomStyles(
        linkColor: linkColor,
        borderColor: textStyle.color ?? linkColor,
      ),
      customWidgetBuilder: (element) {
        final src = element.attributes['src'] ?? '';
        if (buildImage == null ||
            element.localName != 'img' ||
            !src.startsWith('jidoujisho://')) {
          return null;
        }

        return InlineCustomWidget(child: buildImage!(element.attributes));
      },
    );
  }
}

/// The style of a definition's HTML, on top of the text style. Links are
/// underlined here because in the e-ink theme nothing else tells them from
/// the text.
CustomStylesBuilder dictionaryCustomStyles({
  required Color linkColor,
  required Color borderColor,
}) {
  final link = {
    'color': _cssColour(linkColor),
    'text-decoration': 'underline',
  };
  final cell = {'border': '0.3px solid ${_cssColour(borderColor)}'};
  // List markers are drawn in the start padding: 2.5em fits the widest,
  // such as ア、, at any font size.
  const list = {'padding': '0', 'padding-inline-start': '2.5em'};
  const item = {'padding': '0'};

  return (element) {
    switch (element.localName) {
      case 'a':
        return link;
      case 'td':
      case 'th':
        return cell;
      case 'ul':
        return list;
      case 'li':
        return item;
    }

    return null;
  };
}

String _cssColour(Color colour) {
  final argb = colour.toARGB32();
  final alpha = (argb >> 24 & 0xff) / 0xff;

  return 'rgba(${argb >> 16 & 0xff}, ${argb >> 8 & 0xff}, ${argb & 0xff}, '
      '$alpha)';
}

/// Handles image rendering of images in a dictionary definition.
class JidoujishoDictionaryImage extends ConsumerWidget {
  /// Initialise this widget.
  const JidoujishoDictionaryImage({
    required this.entry,
    required this.attributes,
    super.key,
  });

  /// Dictionary entry to be rendered.
  final DictionaryEntry entry;

  /// Attributes of the image's element.
  final Map<Object, String> attributes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final src = (attributes['src'] ?? '').replaceFirst('jidoujisho://', '');

    final width = double.tryParse(
        (attributes['width'] ?? '').replaceAll(RegExp(r'\D'), ''));
    final height = double.tryParse(
        (attributes['height'] ?? '').replaceAll(RegExp(r'\D'), ''));

    final directory = ref
        .read(dictionaryResourceDirectoryProvider(entry.dictionary.id));
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Image.file(
          File(path.join(directory.path, src)),
          height: height,
          width: width,
          scale: 3,
        )
      ],
    );
  }
}

/// Special delegate for text selection from a dictionary search result.
class DictionarySelectionDelegate
    extends MultiSelectableSelectionContainerDelegate {
  /// Initialise this widget.
  DictionarySelectionDelegate({
    required this.onTextSelectionGuessLength,
  });

  /// Callback with a [JidoujishoTextSelection] which contains the text of all
  /// selectables as well as a [TextRange] representing the substring to use
  /// for dictionary search. Returns the guess length of the text selection.
  final JidoujishoTextSelection Function(JidoujishoTextSelection)
      onTextSelectionGuessLength;

  // This method is called when newly added selectable is in the current
  // selected range.
  @override
  void ensureChildUpdated(Selectable selectable) {}

  /// Handles a [JidoujishoTextSelection].
  SelectionResult handleTextSelection(
      SelectWordSelectionEvent event, JidoujishoTextSelection selection) {
    handleClearSelection(const ClearSelectionEvent());

    super.handleSelectWord(event);
    while ((getSelectedContent()?.plainText ?? '').length > 1) {
      super.handleGranularlyExtendSelection(
        const GranularlyExtendSelectionEvent(
            forward: false,
            isEnd: true,
            granularity: TextGranularity.character),
      );
    }

    final highlightLength = selection.textInside.length;

    SelectionResult? result;
    for (int i = 0; i < highlightLength - 1; i++) {
      result = super.handleGranularlyExtendSelection(
        const GranularlyExtendSelectionEvent(
          forward: true,
          isEnd: true,
          granularity: TextGranularity.character,
        ),
      );
    }

    return result ?? super.handleSelectWord(event);
  }

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) {
    // _expectSearchSelection = event is SelectWordSelectionEvent;
    return super.dispatchSelectionEvent(event);
  }

  //  bool _expectSearchSelection = false;
  SelectionEvent? _lastEvent;
  JidoujishoTextSelection? _guessSelection;
  JidoujishoTextSelection? _searchSelection;

  @override
  SelectionResult handleSelectWord(SelectWordSelectionEvent event) {
    if (_searchSelection != null && _lastEvent == event) {
      final selection = _searchSelection;
      _searchSelection = null;

      final startDiff = selection!.range.start - _guessSelection!.range.start;
      final endDiff = selection.range.end - _guessSelection!.range.end;

      SelectionResult? result;
      for (int i = 0; i < startDiff.abs(); i++) {
        result = super.handleGranularlyExtendSelection(
          GranularlyExtendSelectionEvent(
            forward: !startDiff.isNegative,
            isEnd: true,
            granularity: TextGranularity.character,
          ),
        );
      }

      for (int i = 0; i < endDiff.abs(); i++) {
        result = super.handleGranularlyExtendSelection(
          GranularlyExtendSelectionEvent(
            forward: !endDiff.isNegative,
            isEnd: true,
            granularity: TextGranularity.character,
          ),
        );
      }

      return result!;
    }

    super.handleSelectWord(event);
    _lastEvent = event;
    // _expectSearchSelection = true;

    if (!(currentSelectionEndIndex < selectables.length &&
        currentSelectionEndIndex >= 0)) {
      return handleClearSelection(const ClearSelectionEvent());
    }

    handleGranularlyExtendSelection(
      const GranularlyExtendSelectionEvent(
        forward: false,
        isEnd: true,
        granularity: TextGranularity.document,
      ),
    );

    handleClearSelection(const ClearSelectionEvent());

    final textBefore = getSelectedContent()?.plainText ?? '';

    super.handleSelectWord(event);
    handleGranularlyExtendSelection(
      const GranularlyExtendSelectionEvent(
        forward: true,
        isEnd: true,
        granularity: TextGranularity.document,
      ),
    );

    final textAfter = getSelectedContent()?.plainText ?? '';

    final text = '$textBefore$textAfter';

    final eventSelection = JidoujishoTextSelection(
      text: text,
      range: TextRange(
        start: textBefore.length,
        end: text.length,
      ),
    );

    late SelectionResult result;
    final guessSelection = onTextSelectionGuessLength(eventSelection);
    result = handleTextSelection(event, guessSelection);

    // onTextSelectionSearchLength(eventSelection, (searchSelection) {
    //   _guessSelection = guessSelection;
    //   _searchSelection = searchSelection;
    //   if (getSelectedContent()?.plainText == guessSelection.textInside &&
    //       searchSelection.textInside != guessSelection.textInside) {
    //     dispatchSelectionEvent(event);
    //   }
    // });

    return result;
  }
}
