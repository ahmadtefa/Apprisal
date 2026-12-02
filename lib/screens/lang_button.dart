import 'package:flutter/material.dart';

import '../data/store.dart';
import '../i18n.dart';

/// Switches the screen language. Shows the language it will switch TO.
class LangButton extends StatelessWidget {
  const LangButton({super.key, required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) {
    final toEnglish = context.isArabic;
    return TextButton.icon(
      key: const Key('lang-switch'),
      onPressed: () => store.setLanguage(toEnglish ? 'en' : 'ar'),
      icon: const Icon(Icons.translate),
      label: Text(toEnglish ? 'English' : 'العربية'),
    );
  }
}
