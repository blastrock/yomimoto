import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yuuna/utils.dart';

/// Pumps a [JidoujishoSearchBar] on [controller] as the whole page body.
Future<void> pumpBar(
  WidgetTester tester,
  JidoujishoSearchBarController controller, {
  List<Widget> Function({required bool isOpen}) leading =
      JidoujishoSearchBar.noActions,
  List<Widget> Function({required bool isOpen}) trailing =
      JidoujishoSearchBar.noActions,
  bool progress = false,
  Duration debounceDelay = Duration.zero,
  ValueChanged<String>? onQueryChanged,
  ValueChanged<bool>? onOpenChanged,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: JidoujishoSearchBar(
          controller: controller,
          hint: 'Search',
          bodyBuilder: (_) => const Text('body'),
          leading: leading,
          trailing: trailing,
          progress: progress,
          debounceDelay: debounceDelay,
          onQueryChanged: onQueryChanged,
          onOpenChanged: onOpenChanged,
        ),
      ),
    ),
  );
}

void main() {
  test('open and close notify once and close clears the query', () {
    final controller = JidoujishoSearchBarController();
    int notified = 0;
    controller.addListener(() => notified++);

    controller.open();
    controller.open();
    expect(controller.isOpen, isTrue);
    expect(notified, 1);

    controller.query = 'abc';
    controller.close();
    controller.close();
    expect(controller.isClosed, isTrue);
    expect(controller.query, '');
    expect(notified, 2);
  });

  test('clear empties the query and keeps the bar open', () {
    final controller = JidoujishoSearchBarController(isOpen: true)
      ..query = 'abc';

    controller.clear();

    expect(controller.query, '');
    expect(controller.isOpen, isTrue);
  });

  testWidgets('the body shows only while open', (tester) async {
    final controller = JidoujishoSearchBarController();
    final opened = <bool>[];
    await pumpBar(tester, controller, onOpenChanged: opened.add);

    expect(find.text('body'), findsNothing);
    expect(find.text('Search'), findsOneWidget);

    await tester.tap(find.byType(SearchBar));
    await tester.pump();

    expect(find.text('body'), findsOneWidget);
    expect(controller.isOpen, isTrue);
    expect(controller.focusNode.hasFocus, isTrue);
    expect(opened, [true]);
  });

  testWidgets('the keyboard reaches the field right after opening',
      (tester) async {
    final controller = JidoujishoSearchBarController();
    await pumpBar(tester, controller);

    await tester.tap(find.byType(SearchBar));
    await tester.pump();
    tester.testTextInput.enterText('ab');
    await tester.pump();

    expect(controller.query, 'ab');
  });

  testWidgets('focusing a closed bar without a tap opens it', (tester) async {
    final controller = JidoujishoSearchBarController();
    await pumpBar(tester, controller);

    await tester.longPress(find.byType(TextField));
    await tester.pump();

    expect(controller.isOpen, isTrue);
    expect(find.text('body'), findsOneWidget);
  });

  testWidgets('leading and trailing are built for the open state',
      (tester) async {
    final controller = JidoujishoSearchBarController();
    await pumpBar(
      tester,
      controller,
      leading: ({required isOpen}) => [Text(isOpen ? 'back' : 'dict')],
      trailing: ({required isOpen}) => [Text(isOpen ? 'history' : 'sweep')],
    );

    expect(find.text('dict'), findsOneWidget);
    expect(find.text('sweep'), findsOneWidget);
    expect(find.text('back'), findsNothing);

    controller.open();
    await tester.pump();

    expect(find.text('back'), findsOneWidget);
    expect(find.text('history'), findsOneWidget);
    expect(find.text('dict'), findsNothing);
  });

  testWidgets('starting open shows the body without focusing',
      (tester) async {
    final controller = JidoujishoSearchBarController(isOpen: true);
    await pumpBar(tester, controller);

    expect(find.text('body'), findsOneWidget);
    expect(controller.focusNode.hasFocus, isFalse);
  });

  testWidgets('system back closes an open bar instead of popping',
      (tester) async {
    final controller = JidoujishoSearchBarController();
    final opened = <bool>[];
    await tester.pumpWidget(const MaterialApp(home: Text('home')));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: JidoujishoSearchBar(
            controller: controller,
            hint: 'Search',
            bodyBuilder: (_) => const Text('body'),
            onOpenChanged: opened.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    controller.open();
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(JidoujishoSearchBar), findsOneWidget);
    expect(controller.isClosed, isTrue);
    expect(opened, [true, false]);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('queries are debounced, empty ones are not', (tester) async {
    final controller = JidoujishoSearchBarController(isOpen: true);
    final queries = <String>[];
    await pumpBar(
      tester,
      controller,
      debounceDelay: const Duration(milliseconds: 250),
      onQueryChanged: queries.add,
    );

    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'ab');
    expect(queries, isEmpty);

    await tester.pump(const Duration(milliseconds: 250));
    expect(queries, ['ab']);

    controller.clear();
    await tester.pump();
    expect(queries, ['ab', '']);
  });

  testWidgets('closing before the debounce fires delivers only the empty '
      'query', (tester) async {
    final controller = JidoujishoSearchBarController(isOpen: true);
    final queries = <String>[];
    await pumpBar(
      tester,
      controller,
      debounceDelay: const Duration(milliseconds: 250),
      onQueryChanged: queries.add,
    );

    await tester.enterText(find.byType(TextField), 'ab');
    controller.close();
    await tester.pump(const Duration(milliseconds: 300));

    expect(queries, ['']);
  });

  testWidgets('disposing with a debounce pending calls nothing',
      (tester) async {
    final controller = JidoujishoSearchBarController(isOpen: true);
    final queries = <String>[];
    await pumpBar(
      tester,
      controller,
      debounceDelay: const Duration(milliseconds: 250),
      onQueryChanged: queries.add,
    );

    await tester.enterText(find.byType(TextField), 'ab');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));

    expect(queries, isEmpty);
  });

  testWidgets('the progress line shows only while searching', (tester) async {
    final controller = JidoujishoSearchBarController();
    await pumpBar(tester, controller);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await pumpBar(tester, controller, progress: true);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('the search/clear button clears a query and toggles an empty '
      'bar', (tester) async {
    final controller = JidoujishoSearchBarController();
    await pumpBar(
      tester,
      controller,
      trailing: ({required isOpen}) =>
          [JidoujishoSearchClearButton(controller: controller)],
    );

    expect(find.byIcon(Icons.search), findsOneWidget);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    expect(controller.isOpen, isTrue);

    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    expect(controller.isClosed, isTrue);

    controller.open();
    controller.query = 'x';
    await tester.pump();
    expect(find.byIcon(Icons.clear), findsOneWidget);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pump();
    expect(controller.query, '');
    expect(controller.isOpen, isTrue);
  });
}
