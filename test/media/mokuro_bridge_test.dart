import 'package:flutter_test/flutter_test.dart';
import 'package:yuuna/media.dart';

void main() {
  group('MokuroReadyEvent', () {
    test('is compatible with the same protocol version only', () {
      expect(MokuroBridge.protocolVersion, 4);
      expect(MokuroReadyEvent.fromJson({'protocolVersion': 4}).isCompatible,
          isTrue);
      expect(MokuroReadyEvent.fromJson({'protocolVersion': 3}).isCompatible,
          isFalse);
    });
  });

  group('MokuroTapEvent', () {
    test('reads a tap on a character', () {
      MokuroTapEvent event = MokuroTapEvent.fromJson({
        'type': 'tap',
        'text': 'あい',
        'offset': 1,
        'page': 3,
        'x': 10.6,
        'y': 20.2,
      });

      expect(event.text, 'あい');
      expect(event.offset, 1);
      expect(event.page, 3);
      expect(event.x, 11);
      expect(event.y, 20);
      expect(event.isDismiss, isFalse);
    });

    test('reads a dismiss', () {
      MokuroTapEvent event = MokuroTapEvent.fromJson({
        'type': 'tap',
        'text': '',
        'offset': -1,
        'page': -1,
        'x': 5,
        'y': 6,
      });

      expect(event.isDismiss, isTrue);
    });
  });

  group('MokuroTurnEvent', () {
    test('reads the zoom asked for', () {
      expect(MokuroTurnEvent.fromJson({'type': 'turn', 'zoom': 2.5}).zoom,
          2.5);
      expect(MokuroTurnEvent.fromJson({'type': 'turn', 'zoom': 1}).zoom, 1.0);
    });
  });

  group('MokuroPageEvent', () {
    test('reads the pages shown', () {
      MokuroPageEvent event = MokuroPageEvent.fromJson({
        'pages': [5, 6],
        'count': 200,
        'zoom': 1,
        'left': 0,
        'top': 12.5,
      });

      expect(event.pages, [5, 6]);
      expect(event.count, 200);
      expect(event.first, 5);
      expect(event.last, 6);
      expect(event.zoom, 1.0);
      expect(event.left, 0.0);
      expect(event.top, 12.5);
    });

    test('scrolls to the row at its zoom, in physical pixels', () {
      MokuroPageEvent event = MokuroPageEvent.fromJson({
        'pages': [4],
        'count': 10,
        'zoom': 2,
        'left': 100.5,
        'top': 0,
      });

      expect(event.scrollOffset(2), (x: 402, y: 0));
    });
  });
}
