import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:yuuna/creator.dart';
import 'package:yuuna/models.dart';

/// An enhancement used effectively as a shortcut for clearing the contents
/// of a [CreatorModel] pertaining to a certain field.
class ClearFieldEnhancement extends Enhancement {
  /// Initialise this enhancement with the hardset parameters.
  ClearFieldEnhancement({required super.field})
      : super(
          label: 'Clear Field',
          description: 'Quickly empty the content of a field.',
          icon: Icons.clear,
        );

  @override
  Future<void> enhanceCreatorParams({
    required BuildContext context,
    required WidgetRef ref,
    required AppModel appModel,
    required CreatorModel creatorModel,
    required EnhancementTriggerCause cause,
  }) async {
    creatorModel.clearField(
      field,
      overrideLocks: true,
      savedTags: '',
    );
  }
}
