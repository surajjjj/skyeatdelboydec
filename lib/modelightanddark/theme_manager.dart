// lib/theme_manager.dart
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// A comprehensive theme manager that handles light/dark mode detection
/// and provides real-time theme switching without app restart.
class ThemeManager extends ChangeNotifier {
  // Private constructor for singleton pattern
  ThemeManager._privateConstructor() {
    // Initialize with system brightness
    _currentBrightness = SchedulerBinding.instance.window.platformBrightness;
  }

  // Singleton instance
  static final ThemeManager _instance = ThemeManager._privateConstructor();

  // Factory constructor to return the same instance
  factory ThemeManager() => _instance;

  // Current brightness state
  Brightness _currentBrightness = Brightness.light;

  // Getter for current brightness
  Brightness get currentBrightness => _currentBrightness;

  // Check if dark mode is active
  bool get isDarkMode => _currentBrightness == Brightness.dark;

  // Listen to system theme changes
  void listenToSystemThemeChanges() {
    // This will be called when the system theme changes
    WidgetsBinding.instance.addObserver(_ThemeObserver(this));
  }

  // Update theme when system changes
  void updateTheme(Brightness newBrightness) {
    if (_currentBrightness != newBrightness) {
      _currentBrightness = newBrightness;
      notifyListeners();
    }
  }

  // Dispose method
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(_ThemeObserver(this));
    super.dispose();
  }
}

/// Observer class to listen to system theme changes
class _ThemeObserver extends WidgetsBindingObserver {
  final ThemeManager themeManager;

  _ThemeObserver(this.themeManager);

  @override
  void didChangePlatformBrightness() {
    final brightness = SchedulerBinding.instance.window.platformBrightness;
    themeManager.updateTheme(brightness);
  }
}