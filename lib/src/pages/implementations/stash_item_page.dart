import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;
import 'package:yuuna/creator.dart';
import 'package:yuuna/media.dart';
import 'package:yuuna/pages.dart';
import 'package:yuuna/utils.dart';

/// Everything stored for one stashed word. Its app bar opens the word in the
/// dictionary and exports a card; its menu jumps to the word in the book,
/// opens the card creator and deletes the word.
class StashItemPage extends BasePage {
  /// Create the page for [item], stashed from [mediaItem].
  const StashItemPage({
    required this.item,
    required this.mediaItem,
    required this.resolved,
    super.key,
  });

  /// The stashed word.
  final StashItem item;

  /// The book the word was stashed from.
  final MediaItem mediaItem;

  /// [item]'s word found in the dictionaries.
  final ResolvedStashItem resolved;

  @override
  BasePageState<StashItemPage> createState() => _StashItemPageState();
}

class _StashItemPageState extends BasePageState<StashItemPage> {
  StashItem get item => widget.item;

  ResolvedStashItem get _resolved => widget.resolved;
  late Future<Color?> _duplicateColour;

  InstantExportAction get _instantExport =>
      appModelNoUpdate.quickActions[InstantExportAction.key]!
          as InstantExportAction;

  CardCreatorAction get _cardCreator =>
      appModelNoUpdate.quickActions[CardCreatorAction.key]!
          as CardCreatorAction;

  CreatorContext get _creatorContext => CreatorContext(
        sentence: item.getSelection(),
        mediaItem: widget.mediaItem,
        imageData: widget.mediaItem
            .getMediaSource(appModel: appModelNoUpdate)
            .imageDataFor(
              appModel: appModelNoUpdate,
              item: widget.mediaItem,
              position: item.position,
            ),
      );

  @override
  void initState() {
    super.initState();
    _duplicateColour = _instantExport.getIconColor(
      appModel: appModelNoUpdate,
      heading: _resolved.heading,
    );
  }

  Future<void> _jump() async {
    MediaSource source =
        widget.mediaItem.getMediaSource(appModel: appModelNoUpdate);
    await (source as ReaderMediaSource).peek(
      ref: ref,
      appModel: appModelNoUpdate,
      item: widget.mediaItem,
      position: item.position,
    );
  }

  Future<void> _export() async {
    await _instantExport.exportCard(
      context: context,
      ref: ref,
      appModel: appModelNoUpdate,
      heading: _resolved.heading,
      selectedEntry: _resolved.entry,
      creatorContext: _creatorContext,
    );
    _refreshDuplicateColour();
  }

  Future<void> _openCreator() async {
    await _cardCreator.openCreatorFor(
      context: context,
      ref: ref,
      appModel: appModelNoUpdate,
      creatorModel: creatorModelNoUpdate,
      heading: _resolved.heading,
      selectedEntry: _resolved.entry,
      creatorContext: _creatorContext,
    );
    _refreshDuplicateColour();
  }

  Future<void> _openDictionary() async {
    await appModelNoUpdate.openRecursiveDictionarySearch(searchTerm: item.term);
    _refreshDuplicateColour();
  }

  void _refreshDuplicateColour() {
    if (!mounted) {
      return;
    }
    setState(() {
      _duplicateColour = _instantExport.getIconColor(
        appModel: appModelNoUpdate,
        heading: _resolved.heading,
      );
    });
  }

  Future<void> _delete() async {
    bool confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            content: Text(t.stash_delete_one),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  t.dialog_delete,
                  style: TextStyle(color: theme.colorScheme.primary),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(t.dialog_cancel),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) {
      return;
    }

    await appModelNoUpdate.deleteStashItems([item.id!]);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: Text(item.term),
        actions: [
          IconButton(
            icon: const Icon(Icons.format_list_numbered),
            tooltip: t.stash_open_dictionary,
            onPressed: _openDictionary,
          ),
          FutureBuilder<Color?>(
            future: _duplicateColour,
            builder: (context, snapshot) => IconButton(
              icon: Icon(_instantExport.icon, color: snapshot.data),
              tooltip: _instantExport.label,
              onPressed: _export,
            ),
          ),
          buildMenu(),
        ],
      ),
      body: SafeArea(child: buildDetails()),
    );
  }

  /// Jump to word, Card Creator and Delete.
  Widget buildMenu() {
    return PopupMenuButton<VoidCallback>(
      icon: const Icon(Icons.more_vert),
      tooltip: t.show_options,
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        buildMenuItem(
          icon: Icons.auto_stories_outlined,
          label: t.stash_jump,
          action: _jump,
        ),
        buildMenuItem(
          icon: _cardCreator.icon,
          label: _cardCreator.label,
          action: _openCreator,
        ),
        buildMenuItem(
          icon: Icons.delete_outline,
          label: t.options_delete,
          action: _delete,
        ),
      ],
    );
  }

  /// An item of [buildMenu].
  PopupMenuItem<VoidCallback> buildMenuItem({
    required IconData icon,
    required String label,
    required VoidCallback action,
  }) {
    return PopupMenuItem<VoidCallback>(
      value: action,
      child: Row(
        children: [
          Icon(icon),
          const SizedBox(width: Spacing.normal),
          Text(label),
        ],
      ),
    );
  }

  /// The stored data of the word.
  Widget buildDetails() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          t.stash_added_on(
            date: intl.DateFormat.yMMMd().add_Hm().format(item.dateAdded),
          ),
          style: textTheme.bodySmall?.copyWith(
            color: theme.unselectedWidgetColor,
          ),
        ),
        const SizedBox(height: Spacing.small),
        SelectableText(item.term, style: textTheme.headlineMedium),
        if (item.reading.isNotEmpty && item.reading != item.term)
          SelectableText(item.reading, style: textTheme.titleMedium),
        const SizedBox(height: Spacing.normal),
        buildSentence(),
        const SizedBox(height: Spacing.semiBig),
        Text(
          item.dictionaryName ?? t.stash_all_dictionaries,
          style: textTheme.labelLarge?.copyWith(
            color: theme.unselectedWidgetColor,
          ),
        ),
        const SizedBox(height: Spacing.small),
        for (String definition in item.definitions)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: SelectableText(definition),
          ),
        if (!_resolved.found) ...[
          const SizedBox(height: Spacing.normal),
          Row(
            children: [
              Icon(Icons.info_outline, color: theme.unselectedWidgetColor),
              const SizedBox(width: Spacing.small),
              Expanded(
                child: Text(
                  t.stash_entry_missing,
                  style: TextStyle(color: theme.unselectedWidgetColor),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// The sentence with the word highlighted.
  Widget buildSentence() {
    JidoujishoTextSelection selection = item.getSelection();
    if (selection.textInside.isEmpty) {
      return SelectableText(item.sentence, style: textTheme.bodyLarge);
    }

    return SelectableText.rich(
      TextSpan(
        style: textTheme.bodyLarge,
        children: [
          TextSpan(text: selection.textBefore),
          TextSpan(
            text: selection.textInside,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          TextSpan(text: selection.textAfter),
        ],
      ),
    );
  }
}
