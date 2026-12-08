import 'package:flutter/material.dart';
import 'package:yuuna/media.dart';
import 'package:yuuna/pages.dart';
import 'package:yuuna/utils.dart';

/// The words stashed while reading a book, in reading order, or those of
/// every book, oldest first. Long-press selects items for deletion.
class StashPage extends BasePage {
  /// Create the page for [item]'s stash, or every book's when [item] is null.
  const StashPage({
    this.item,
    super.key,
  });

  /// The book whose stash is shown; null shows every book's stash.
  final MediaItem? item;

  @override
  BasePageState<StashPage> createState() => _StashPageState();
}

class _StashPageState extends BasePageState<StashPage> {
  List<BookStashItem> _items = [];
  final Set<int> _selected = {};

  bool get _isSelecting => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _items = _load();
  }

  List<BookStashItem> _load() {
    MediaItem? book = widget.item;
    if (book == null) {
      return appModelNoUpdate.getAllStashItems();
    }

    return [
      for (StashItem item in appModelNoUpdate.getStashItems(book))
        (item: item, mediaItem: book),
    ];
  }

  void _reload() {
    if (!mounted) {
      return;
    }
    setState(() {
      _items = _load();
      _selected
          .removeWhere((id) => !_items.any((entry) => entry.item.id == id));
    });
  }

  void _toggle(StashItem item) {
    setState(() {
      if (!_selected.remove(item.id)) {
        _selected.add(item.id!);
      }
    });
  }

  Future<void> _open(BookStashItem entry) async {
    ResolvedStashItem resolved =
        await appModelNoUpdate.resolveStashItem(entry.item);
    if (!mounted) {
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StashItemPage(
          item: entry.item,
          mediaItem: entry.mediaItem,
          resolved: resolved,
        ),
      ),
    );
    _reload();
  }

  Future<void> _deleteSelected() async {
    bool confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            content: Text(t.stash_delete_confirm(n: _selected.length)),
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
    if (!confirmed) {
      return;
    }

    await appModelNoUpdate.deleteStashItems(_selected.toList());
    _selected.clear();
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSelecting,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          setState(_selected.clear);
        }
      },
      child: Scaffold(
        appBar: _isSelecting ? buildSelectionAppBar() : buildAppBar(),
        body: SafeArea(
          child: _items.isEmpty ? buildPlaceholder() : buildList(),
        ),
      ),
    );
  }

  /// The app bar outside selection mode.
  PreferredSizeWidget buildAppBar() {
    return AppBar(
      titleSpacing: 8,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.stash),
          Text(
            widget.item?.title ?? t.stash_all_books,
            style: textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// The app bar in selection mode.
  PreferredSizeWidget buildSelectionAppBar() {
    return AppBar(
      titleSpacing: 8,
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: t.dialog_cancel,
        onPressed: () => setState(_selected.clear),
      ),
      title: Text(t.stash_selected(n: _selected.length)),
      actions: [
        IconButton(
          icon: const Icon(Icons.select_all),
          tooltip: t.stash_select_all,
          onPressed: () => setState(() {
            _selected.addAll(_items.map((entry) => entry.item.id!));
          }),
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: t.dialog_delete,
          onPressed: _deleteSelected,
        ),
      ],
    );
  }

  /// Shown when the book has no stashed words.
  Widget buildPlaceholder() {
    return Center(
      child: JidoujishoPlaceholderMessage(
        icon: AppIcons.stashOutlined,
        message: t.stash_empty,
      ),
    );
  }

  /// The stashed words.
  Widget buildList() {
    return ListView.builder(
      itemCount: _items.length,
      itemBuilder: (context, index) => buildTile(_items[index]),
    );
  }

  /// One stashed word: the term with its reading, and its meanings on one
  /// line, then its book's title when every book is shown.
  Widget buildTile(BookStashItem entry) {
    StashItem item = entry.item;
    bool isSelected = _selected.contains(item.id);
    bool showReading = item.reading.isNotEmpty && item.reading != item.term;

    Widget definitions = Text(
      item.definitions.join(' • '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    return ListTile(
      selected: isSelected,
      isThreeLine: widget.item == null,
      leading: _isSelecting
          ? Icon(isSelected ? Icons.check_box : Icons.check_box_outline_blank)
          : null,
      title: Text(
        showReading ? '${item.term}【${item.reading}】' : item.term,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: widget.item != null
          ? definitions
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                definitions,
                Text(
                  entry.mediaItem.overrideTitle ?? entry.mediaItem.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
      onTap: () => _isSelecting ? _toggle(item) : _open(entry),
      onLongPress: () => _toggle(item),
    );
  }
}
