import 'package:yuuna/creator.dart';
import 'package:yuuna/models.dart';

/// A user-generated mapping to allow customisation of the fields exported from
/// the application. A mapping is bound to a [model], which must have a length
/// of fields equal or more than the length of [getExportFields].
class AnkiMapping {
  /// Initialise a model mapping with the given parameters.
  AnkiMapping({
    required this.label,
    required this.model,
    required this.exportFieldKeys,
    required this.creatorFieldKeys,
    required this.creatorCollapsedFieldKeys,
    required this.order,
    required this.tags,
    required this.exportMediaTags,
    required this.useBrTags,
    required this.prependDictionaryNames,
    this.id,
  });

  /// Get the default mapping that is included with the application at first
  /// startup.
  factory AnkiMapping.defaultMapping({
    required int order,
  }) {
    return AnkiMapping(
      label: standardProfileName,
      model: standardModelName,
      exportFieldKeys: [
        TermField.key,
        ReadingField.key,
        FuriganaField.key,
        SentenceField.key,
        ClozeBeforeField.key,
        ClozeInsideField.key,
        ClozeAfterField.key,
        MeaningField.key,
        ExpandedMeaningField.key,
        CollapsedMeaningField.key,
        NotesField.key,
        ContextField.key,
        FrequencyField.key,
        PitchAccentField.key,
        ImageField.key,
        AudioField.key,
        AudioSentenceField.key,
      ],
      creatorFieldKeys: defaultCreatorFieldKeys,
      creatorCollapsedFieldKeys: defaultCreatorCollapsedFieldKeys,
      order: order,
      tags: [standardModelName],
      exportMediaTags: true,
      useBrTags: true,
      prependDictionaryNames: true,
    );
  }

  /// Default fields to show upon opening the Card Creator.
  static const List<String> defaultCreatorFieldKeys = [
    SentenceField.key,
    TermField.key,
    ReadingField.key,
    MeaningField.key,
    NotesField.key,
    ImageField.key,
    AudioField.key,
    AudioSentenceField.key,
  ];

  /// Default fields to show upon opening the Card Creator.
  static const List<String> defaultCreatorCollapsedFieldKeys = [
    TagsField.key,
    ContextField.key,
    ClozeBeforeField.key,
    ClozeInsideField.key,
    ClozeAfterField.key,
    FuriganaField.key,
    FrequencyField.key,
    PitchAccentField.key,
  ];

  /// The default mapping name which cannot be deleted or reused.
  static const String standardModelName = 'Yomimoto';

  /// The default mapping name which cannot be deleted or reused.
  static const String standardProfileName = 'Standard';

  /// The id of the standard profile, which the database creates first and
  /// which cannot be deleted.
  static const int standardProfileId = 1;

  /// A unique identifier for the purposes of database storage.
  int? id;

  /// The name of this mapping.
  final String label;

  /// The name of the model to use when exporting with this mapping.
  final String model;

  /// Returns the unique key equivalents of the field in [getExportFields] that
  /// can be stored in a database.
  List<String?> exportFieldKeys;

  /// Returns the unique key equivalents of the field in [getCreatorFields]
  /// that can be stored in a database.
  List<String> creatorFieldKeys;

  /// Returns the unique key equivalents of the field in
  /// [getCreatorCollapsedFields] that can be stored in a database.
  List<String> creatorCollapsedFieldKeys;

  /// A collection of tags to always include when exporting with this mapping.
  final List<String> tags;

  /// Whether or not this mapping has any non-empty fields set.
  bool get isExportFieldsEmpty =>
      exportFieldKeys.where((e) => e != null).isEmpty;

  /// Whether or not this mapping exports image and audio HTML/Anki syntax
  /// or only shows the filename. If null, will be considered false.
  bool? exportMediaTags;

  /// Whether or not this mapping exports <br> tags instead of \n.
  bool? useBrTags;

  /// Whether or not to add the dictionary name before the meaning.
  bool? prependDictionaryNames;

  /// The order of this dictionary in terms of user sorting, relative to other
  /// dictionaries.
  int order;

  /// Convert unique keys to fields.
  List<Field?> keysToFieldsNullable(List<String?> keys) {
    List<Field?> fields = [];

    for (String? key in keys) {
      if (key == null) {
        fields.add(null);
      } else {
        Field field = fieldsByKey[key]!;
        fields.add(field);
      }
    }

    return fields;
  }

  /// Convert unique keys to fields.
  List<Field> keysToFields(List<String> keys) {
    List<Field> fields = [];

    for (String key in keys) {
      Field field = fieldsByKey[key]!;
      fields.add(field);
    }

    return fields;
  }

  /// The ordering of the fields to use when exporting with this mapping. The
  /// length of this must be less or equal the length of the model being used
  /// for export to work correctly.
  List<Field?> getExportFields() => keysToFieldsNullable(exportFieldKeys);

  /// The ordering of the fields to show in the Creator.
  List<Field> getCreatorFields() => keysToFields(creatorFieldKeys);

  /// The ordering of the fields to hide in the Creator.
  List<Field> getCreatorCollapsedFields() =>
      keysToFields(creatorCollapsedFieldKeys);

  /// Creates a deep copy of this mapping but with the given variables replaced
  /// with the new values.
  AnkiMapping copyWith({
    String? label,
    String? model,
    List<String?>? exportFieldKeys,
    List<String>? creatorFieldKeys,
    List<String>? creatorCollapsedFieldKeys,
    List<String>? tags,
    int? order,
    int? id,
    bool? exportMediaTags,
    bool? useBrTags,
    bool? prependDictionaryNames,
  }) {
    return AnkiMapping(
      label: label ?? this.label,
      model: model ?? this.model,
      exportFieldKeys: exportFieldKeys ?? this.exportFieldKeys,
      creatorFieldKeys: creatorFieldKeys ?? this.creatorFieldKeys,
      creatorCollapsedFieldKeys:
          creatorCollapsedFieldKeys ?? this.creatorCollapsedFieldKeys,
      tags: tags ?? this.tags,
      order: order ?? this.order,
      id: id ?? this.id,
      exportMediaTags: exportMediaTags ?? this.exportMediaTags,
      useBrTags: useBrTags ?? this.useBrTags,
      prependDictionaryNames:
          prependDictionaryNames ?? this.prependDictionaryNames,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AnkiMapping && label == other.label;

  @override
  int get hashCode => label.hashCode;
}
