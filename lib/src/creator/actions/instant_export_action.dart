import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:yuuna/creator.dart';
import 'package:yuuna/media.dart';
import 'package:yuuna/models.dart';
import 'package:yuuna/dictionary.dart';
import 'package:yuuna/preferences.dart';
import 'package:yuuna/utils.dart';

/// An enhancement used effectively as a shortcut for exporting a card.
class InstantExportAction extends QuickAction {
  /// Initialise this enhancement with the hardset parameters.
  InstantExportAction()
      : super(
          uniqueKey: key,
          label: 'Instant Export',
          description:
              'Export a card with the selected dictionary entry parameters.',
          icon: AppIcons.exportCard,
          closesPopup: true,
        );

  /// Used to identify this enhancement and to allow a constant value for the
  /// default mappings value of [AnkiMapping].
  static const String key = 'instant_export';

  @override
  Future<void> executeAction({
    required BuildContext context,
    required WidgetRef ref,
    required AppModel appModel,
    required CreatorModel creatorModel,
    required DictionaryHeading heading,
    required DictionaryEntry? selectedEntry,
  }) async {
    await exportCard(
      context: context,
      ref: ref,
      appModel: appModel,
      heading: heading,
      selectedEntry: selectedEntry,
      creatorContext: CreatorContext.current(appModel),
    );
  }

  /// Export a card for [heading] straight to Anki, taking the sentence and
  /// media from [creatorContext].
  Future<void> exportCard({
    required BuildContext context,
    required WidgetRef ref,
    required AppModel appModel,
    required DictionaryHeading heading,
    required DictionaryEntry? selectedEntry,
    required CreatorContext creatorContext,
  }) async {
    await appModel.getModelList();
    CreatorModel creatorModel = ref.read(instantExportProvider);

    Map<Field, String> newTextFields = {};
    for (Field field in appModel.activeFields) {
      String? newTextField = field.onCreatorOpenAction(
        ref: ref,
        appModel: appModel,
        creatorModel: creatorModel,
        heading: heading,
        creatorJustLaunched: true,
        selectedEntry: selectedEntry,
        creatorContext: creatorContext,
      );

      if (newTextField != null) {
        newTextFields[field] = newTextField;
      }
    }

    creatorModel.copyContext(
      CreatorFieldValues(textValues: newTextFields),
    );

    for (Field field in appModel.activeFields) {
      /// If a media source has a generate images function, then use that over
      /// any set auto enhancement.
      MediaItem? mediaItem = creatorContext.mediaItem;
      if (mediaItem != null) {
        MediaSource mediaSource = mediaItem.getMediaSource(appModel: appModel);
        if (field is ImageField && mediaSource.overridesAutoImage) {
          await field.setImages(
            appModel: appModel,
            creatorModel: creatorModel,
            searchTerm: '',
            newAutoCannotOverride: true,
            cause: EnhancementTriggerCause.manual,
            generateImages: () {
              return mediaSource.generateImages(
                appModel: appModel,
                item: mediaItem,
                data: creatorContext.imageData,
              );
            },
          );
          continue;
        }
      }

      Enhancement? enhancement = appModel.lastSelectedMapping
          .getAutoFieldEnhancement(appModel: appModel, field: field);

      if (enhancement != null && context.mounted) {
        await enhancement.enhanceCreatorParams(
          context: context,
          ref: ref,
          appModel: appModel,
          creatorModel: creatorModel,
          cause: EnhancementTriggerCause.auto,
        );
      }
    }

    await appModel.addNote(
      creatorFieldValues: creatorModel.getExportDetails(ref),
      mapping: appModel.lastSelectedMapping,
      deck: appModel.preferences.get(Preferences.lastSelectedDeck),
      onSuccess: () {
        creatorModel.clearAll(
          overrideLocks: true,
          savedTags: appModel.preferences.get(Preferences.savedTags),
        );

        /// Need to clear media as these conflict.
        CreatorModel cardCreatorModel = ref.read(creatorProvider);
        cardCreatorModel.clearField(
          ImageField.instance,
          savedTags: appModel.preferences.get(Preferences.savedTags),
        );
        cardCreatorModel.clearField(
          AudioField.instance,
          savedTags: appModel.preferences.get(Preferences.savedTags),
        );
        cardCreatorModel.clearField(
          SentenceField.instance,
          savedTags: appModel.preferences.get(Preferences.savedTags),
        );
      },
    );
  }

  @override
  Future<Color?> getIconColor({
    required AppModel appModel,
    required DictionaryHeading heading,
  }) async {
    bool hasDuplicates = await appModel.checkForDuplicates(heading.term);
    if (hasDuplicates) {
      return Theme.of(appModel.navigatorKey.currentContext!).colorScheme.error;
    } else {
      return null;
    }
  }
}
