// Flutter 3.50 deprecates package:flutter/material.dart in favour of
// package:material_ui, a separate copy of the same classes. Several
// dependencies still build their widgets from the old library, and would not
// see the app's theme or Material ancestors if the app moved alone, so the app
// imports Material through this file until they have moved. See DEBT.md.
// ignore: deprecated_member_use
export 'package:flutter/material.dart';
