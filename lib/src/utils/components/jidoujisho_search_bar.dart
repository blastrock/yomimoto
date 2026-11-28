import 'dart:async';

import 'package:flutter/material.dart';
import 'package:yuuna/utils.dart';

/// Holds the state of a [JidoujishoSearchBar]: whether it is open, its query
/// and its focus. Owned by whoever creates it, who also disposes it.
class JidoujishoSearchBarController extends ChangeNotifier {
  /// Create a controller, closed unless [isOpen] says otherwise. A controller
  /// created open does not take the focus.
  JidoujishoSearchBarController({this._isOpen = false}) {
    focusNode.addListener(_openOnFocus);
  }

  /// A closed bar still holds a live field, which a long-press, a stylus or
  /// the keyboard can focus without a tap: whatever focuses it opens it.
  void _openOnFocus() {
    if (focusNode.hasFocus) {
      open();
    }
  }

  /// The text of the search field.
  final TextEditingController textController = TextEditingController();

  /// The focus of the search field.
  final FocusNode focusNode = FocusNode();

  bool _isOpen;

  /// The current query.
  String get query => textController.text;

  /// Replace the query, with the cursor at its end.
  set query(String value) {
    textController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  /// Whether the bar is open, showing its body.
  bool get isOpen => _isOpen;

  /// Whether the bar is closed.
  bool get isClosed => !_isOpen;

  /// Open the bar and focus its field. Does nothing when already open.
  void open() {
    if (_isOpen) {
      return;
    }

    _isOpen = true;
    focusNode.requestFocus();
    notifyListeners();
  }

  /// Close the bar, unfocusing and clearing its field. Does nothing when
  /// already closed.
  void close() {
    if (!_isOpen) {
      return;
    }

    focusNode.unfocus();
    textController.clear();
    _isOpen = false;
    notifyListeners();
  }

  /// Close the bar when open, open it when closed.
  void toggle() {
    if (_isOpen) {
      close();
    } else {
      open();
    }
  }

  /// Empty the query, leaving the bar open or closed.
  void clear() {
    textController.clear();
  }

  @override
  void dispose() {
    textController.dispose();
    focusNode.dispose();
    super.dispose();
  }
}

/// A search bar at the top of its area. Closed, it shows a hint; open, the
/// area below it shows the body built by [bodyBuilder]. While open, the back
/// action closes it instead of leaving the page.
class JidoujishoSearchBar extends StatefulWidget {
  /// Create a search bar driven by [controller].
  const JidoujishoSearchBar({
    required this.controller,
    required this.hint,
    required this.bodyBuilder,
    this.leading = noActions,
    this.trailing = noActions,
    this.backgroundColor,
    this.backdropColor,
    this.progress = false,
    this.debounceDelay = Duration.zero,
    this.onQueryChanged,
    this.onSubmitted,
    this.onOpenChanged,
    super.key,
  });

  /// The height of the bar.
  static const double height = 48;

  /// The default for [leading] and [trailing]: no buttons.
  static List<Widget> noActions({required bool isOpen}) => const [];

  /// Holds the open state and the query.
  final JidoujishoSearchBarController controller;

  /// Shown in the empty field.
  final String hint;

  /// Builds the body shown below the bar while it is open.
  final WidgetBuilder bodyBuilder;

  /// The buttons before the field, for the given open state.
  final List<Widget> Function({required bool isOpen}) leading;

  /// The buttons after the field, for the given open state.
  final List<Widget> Function({required bool isOpen}) trailing;

  /// The colour of the bar.
  final Color? backgroundColor;

  /// The colour behind the body. Transparent when null.
  final Color? backdropColor;

  /// Whether to show the progress line along the bottom of the bar.
  final bool progress;

  /// How long the query must stay unchanged before [onQueryChanged] is
  /// called. An empty query is reported at once.
  final Duration debounceDelay;

  /// Called with the query once it has settled.
  final ValueChanged<String>? onQueryChanged;

  /// Called with the query when the keyboard's search key is pressed.
  final ValueChanged<String>? onSubmitted;

  /// Called after the bar opens or closes.
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<JidoujishoSearchBar> createState() => _JidoujishoSearchBarState();
}

class _JidoujishoSearchBarState extends State<JidoujishoSearchBar> {
  Timer? _debounce;
  late String _lastQuery;
  late bool _wasOpen;

  @override
  void initState() {
    super.initState();
    _attach(widget.controller);
  }

  @override
  void didUpdateWidget(JidoujishoSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller);
      _debounce?.cancel();
      _attach(widget.controller);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _detach(widget.controller);
    super.dispose();
  }

  void _attach(JidoujishoSearchBarController controller) {
    _lastQuery = controller.query;
    _wasOpen = controller.isOpen;
    controller.addListener(_onOpenChanged);
    controller.textController.addListener(_onTextChanged);
  }

  void _detach(JidoujishoSearchBarController controller) {
    controller.removeListener(_onOpenChanged);
    controller.textController.removeListener(_onTextChanged);
  }

  void _onOpenChanged() {
    final isOpen = widget.controller.isOpen;
    if (isOpen == _wasOpen) {
      return;
    }

    _wasOpen = isOpen;
    setState(() {});
    widget.onOpenChanged?.call(isOpen);
  }

  void _onTextChanged() {
    final query = widget.controller.query;
    if (query == _lastQuery) {
      return;
    }

    _lastQuery = query;
    _debounce?.cancel();
    if (query.isEmpty) {
      widget.onQueryChanged?.call(query);
    } else {
      _debounce = Timer(
        widget.debounceDelay,
        () => widget.onQueryChanged?.call(query),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return PopScope(
      canPop: controller.isClosed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          controller.close();
        }
      },
      child: SizedBox.expand(
        child: Stack(
          children: [
            if (controller.isOpen)
              Positioned.fill(
                child: ColoredBox(
                  color: widget.backdropColor ?? Colors.transparent,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: JidoujishoSearchBar.height,
                    ),
                    child: widget.bodyBuilder(context),
                  ),
                ),
              ),
            // Keyed so that inserting the body before it keeps the field,
            // and with it the keyboard connection.
            Positioned(
              key: const ValueKey('bar'),
              top: 0,
              left: 6,
              right: 6,
              height: JidoujishoSearchBar.height,
              child: buildBar(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildBar(BuildContext context) {
    final controller = widget.controller;
    final theme = Theme.of(context);
    final textStyle = theme.textTheme.titleMedium;
    final leading = widget.leading(isOpen: controller.isOpen);

    return Stack(
      children: [
        SearchBar(
          controller: controller.textController,
          focusNode: controller.focusNode,
          hintText: widget.hint,
          leading: leading.isEmpty
              ? null
              : Row(mainAxisSize: MainAxisSize.min, children: leading),
          trailing: widget.trailing(isOpen: controller.isOpen),
          onTap: controller.open,
          onSubmitted: widget.onSubmitted,
          textInputAction: TextInputAction.search,
          constraints: const BoxConstraints(
            minHeight: JidoujishoSearchBar.height,
            maxHeight: JidoujishoSearchBar.height,
          ),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: widget.backgroundColor == null
              ? null
              : WidgetStatePropertyAll(widget.backgroundColor),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12),
          ),
          textStyle: WidgetStatePropertyAll(textStyle),
          hintStyle: WidgetStatePropertyAll(
            textStyle?.copyWith(color: theme.hintColor),
          ),
        ),
        if (widget.progress)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 2.75,
            child: LinearProgressIndicator(
              color: theme.colorScheme.primary,
              backgroundColor: Colors.transparent,
            ),
          ),
      ],
    );
  }
}

/// The search button of a [JidoujishoSearchBar]: with an empty query it opens
/// or closes the bar, otherwise it clears the query.
class JidoujishoSearchClearButton extends StatelessWidget {
  /// Create the button for the bar driven by [controller].
  const JidoujishoSearchClearButton({
    required this.controller,
    this.size,
    super.key,
  });

  /// The controller of the bar this button acts on.
  final JidoujishoSearchBarController controller;

  /// The size of the icon.
  final double? size;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller.textController,
      builder: (context, value, _) {
        if (value.text.isEmpty) {
          return JidoujishoIconButton(
            size: size,
            tooltip: t.search,
            icon: Icons.search,
            onTap: controller.toggle,
          );
        }

        return JidoujishoIconButton(
          size: size,
          tooltip: t.clear,
          icon: Icons.clear,
          onTap: controller.clear,
        );
      },
    );
  }
}
