import 'package:flutter/material.dart';

/// The two languages of the app, chosen from the device locale.
extension L10n on BuildContext {
  String t(String en, String ko) =>
      Localizations.localeOf(this).languageCode == 'ko' ? ko : en;
}

/// Shows a short message, replacing any earlier one.
void showMessage(ScaffoldMessengerState messenger, String text) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
