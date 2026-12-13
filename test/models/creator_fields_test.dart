import 'package:flutter_test/flutter_test.dart';
import 'package:yuuna/creator.dart';
import 'package:yuuna/models.dart';

void main() {
  // The audio fields create audio players, which need platform channels.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the creator shows every field once, in the fixed order', () {
    expect(creatorShownFields, [
      SentenceField.instance,
      TermField.instance,
      ReadingField.instance,
      MeaningField.instance,
      NotesField.instance,
      ImageField.instance,
      AudioField.instance,
      AudioSentenceField.instance,
    ]);
    expect(creatorCollapsedFields, [
      TagsField.instance,
      ContextField.instance,
      ClozeBeforeField.instance,
      ClozeInsideField.instance,
      ClozeAfterField.instance,
      FuriganaField.instance,
      FrequencyField.instance,
      PitchAccentField.instance,
    ]);
    expect({...creatorShownFields, ...creatorCollapsedFields},
        globalFields.toSet());
    expect(globalFields, hasLength(16));
  });
}
