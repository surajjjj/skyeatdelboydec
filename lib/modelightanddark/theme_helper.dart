// lib/theme_helper.dart
import 'package:flutter/material.dart';

class ThemeHelper {
  static bool isDarkMode(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  static Color getBackgroundColor(BuildContext context) {
    return isDarkMode(context) ? const Color(0xFF121212) : Colors.white;
  }

  static Color getCardColor(BuildContext context) {
    return isDarkMode(context) ? const Color(0xFF1E1E1E) : Colors.white;
  }

  static Color getSecondaryCardColor(BuildContext context) {
    return isDarkMode(context) ? const Color(0xFF2C2C2C) : Colors.grey[50]!;
  }

  static Color getTextColor(BuildContext context) {
    return isDarkMode(context) ? Colors.white : Colors.black87;
  }

  static Color getSecondaryTextColor(BuildContext context) {
    return isDarkMode(context) ? Colors.white70 : Colors.black54;
  }

  static Color getHintTextColor(BuildContext context) {
    return isDarkMode(context) ? Colors.white54 : Colors.grey;
  }

  static Color getDividerColor(BuildContext context) {
    return isDarkMode(context) ? Colors.white24 : Colors.grey[200]!;
  }

  static Color getBorderColor(BuildContext context) {
    return isDarkMode(context) ? Colors.grey[800]! : Colors.grey[300]!;
  }

  static Color getSelectedCardBg(BuildContext context) {
    return isDarkMode(context) ? const Color(0xFF1C3A27) : const Color(0xFFE8F5E9);
  }

  static Color getAppBarColor(BuildContext context) {
    return isDarkMode(context) ? const Color(0xFF121212) : Colors.black;
  }
}