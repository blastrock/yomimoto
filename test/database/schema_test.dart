import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yuuna/database.dart';

import 'generated/schema.dart';

void main() {
  test('the database the app creates matches the version 4 snapshot',
      () async {
    SchemaVerifier verifier = SchemaVerifier(GeneratedHelper());
    AppDatabase db = AppDatabase(await verifier.startAt(4));
    addTearDown(db.close);

    await verifier.migrateAndValidate(db, 4);
  });

  test('upgrading from version 1 drops mokuro catalogs and old volumes',
      () async {
    SchemaVerifier verifier = SchemaVerifier(GeneratedHelper());
    InitializedSchema schema = await verifier.schemaAt(1);
    schema.rawDatabase.execute('''
      INSERT INTO media_item (id, media_source_identifier, media_identifier,
        title, position, duration, can_delete, can_edit, last_opened_at)
      VALUES (1, 'reader_mokuro', 'file:///a.html', 'old', 0, 1, 1, 1, 0),
             (2, 'reader_ttu', 'b.html?id=1', 'book', 0, 1, 0, 1, 0);
      INSERT INTO stash_item (media_item_id, term, reading, definitions,
        sentence, word_start, word_length, position, date_added)
      VALUES (1, '猫', 'ねこ', '[]', '猫', 0, 1, 0, 0),
             (2, '犬', 'いぬ', '[]', '犬', 0, 1, 0, 0);
      INSERT INTO mokuro_catalog (name, url, "order") VALUES ('c', 'u', 0);
      INSERT INTO preference (key, value) VALUES
        ('reader_mokuro/use_dark_theme', 'true'),
        ('reader_mokuro/extend_page_beyond_navbar', 'true'),
        ('reader_mokuro/highlight_on_tap', 'false');
    ''');
    AppDatabase db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    await verifier.migrateAndValidate(db, 4);

    expect(await db.select(db.mediaItems).map((r) => r.id).get(), [2]);
    expect(await db.select(db.stashItems).map((r) => r.term).get(), ['犬']);
    expect(await db.select(db.preferenceEntries).map((r) => r.key).get(),
        ['reader_mokuro/highlight_on_tap']);
  });

  test(
      'upgrading from version 3 drops the per-profile creator columns and '
      'empties removed fields', () async {
    SchemaVerifier verifier = SchemaVerifier(GeneratedHelper());
    InitializedSchema schema = await verifier.schemaAt(3);
    schema.rawDatabase.execute('''
      INSERT INTO anki_mapping (id, label, model, "order", export_field_keys,
        creator_field_keys, creator_collapsed_field_keys, tags, enhancements)
      VALUES (1, 'a', 'm', 0,
        '["term","expanded_meaning",null,"collapsed_meaning",' ||
        '"hidden_meaning","notes"]', '[]', '[]', '[]',
        '{"image":{"-1":"bing_images"}}');
    ''');
    AppDatabase db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    await verifier.migrateAndValidate(db, 4);

    expect(
        await db.select(db.ankiMappings).map((r) => r.exportFieldKeys).get(), [
      ['term', null, null, null, null, 'notes'],
    ]);
  });
}
