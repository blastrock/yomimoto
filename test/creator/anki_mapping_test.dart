import 'package:flutter_test/flutter_test.dart';
import 'package:yuuna/creator.dart';

void main() {
  // The audio fields create audio players, which need platform channels.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the default profile leaves the two removed meaning fields empty', () {
    AnkiMapping mapping = AnkiMapping.defaultMapping(order: 0);

    expect(mapping.exportFieldKeys, hasLength(17));
    expect(mapping.exportFieldKeys[7], MeaningField.key);
    expect(mapping.exportFieldKeys[8], isNull);
    expect(mapping.exportFieldKeys[9], isNull);
    expect(mapping.exportFieldKeys[10], NotesField.key);
    expect(mapping.getExportFields()[8], isNull);
  });
}
