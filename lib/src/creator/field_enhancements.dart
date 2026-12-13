import 'package:yuuna/creator.dart';

/// The enhancements of one creator field: the one run when the creator
/// opens, if any, and the buttons beside the field, in order.
class FieldEnhancements {
  /// Declare a field's enhancements.
  FieldEnhancements({required this.manual, this.auto});

  /// Run on its own when the creator opens and on instant export.
  final Enhancement? auto;

  /// Run by tapping their buttons beside the field, in this order.
  final List<Enhancement> manual;
}
