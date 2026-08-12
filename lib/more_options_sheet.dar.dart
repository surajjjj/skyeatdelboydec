// more_options_sheet.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth_service.dart';
import 'constants/pref_keys.dart';

class MoreOptionsSheet {
  static Map<String, String>? _translations;
  static String _currentLanguage = 'en';

  // Complete fallback translations for all languages
  static final Map<String, Map<String, String>> _fallbackTranslations = {
    'en': {
      'more_options': 'More options',
      'logout': 'Logout',
      'progress_saved': 'Your progress will be saved',
      'logout_confirmation': 'Are you sure you want to logout?',
      'cancel': 'Cancel',
      'logout_failed': 'Logout failed',
      'logging_out': 'Logging out...',
    },
    'hi': {
      'more_options': 'अधिक विकल्प',
      'logout': 'लॉगआउट',
      'progress_saved': 'आपकी प्रगति सहेजी जाएगी',
      'logout_confirmation': 'क्या आप वाकई लॉगआउट करना चाहते हैं?',
      'cancel': 'रद्द करें',
      'logout_failed': 'लॉगआउट विफल',
      'logging_out': 'लॉगआउट हो रहा है...',
    },
    'te': {
      'more_options': 'మరిన్ని ఎంపికలు',
      'logout': 'లాగవుట్',
      'progress_saved': 'మీ పురోగతి సేవ్ చేయబడుతుంది',
      'logout_confirmation': 'మీరు ఖచ్చితంగా లాగవుట్ చేయాలనుకుంటున్నారా?',
      'cancel': 'రద్దు చేయండి',
      'logout_failed': 'లాగవుట్ విఫలమైంది',
      'logging_out': 'లాగవుట్ అవుతోంది...',
    },
    'kn': {
      'more_options': 'ಹೆಚ್ಚಿನ ಆಯ್ಕೆಗಳು',
      'logout': 'ಲಾಗೌಟ್',
      'progress_saved': 'ನಿಮ್ಮ ಪ್ರಗತಿಯನ್ನು ಉಳಿಸಲಾಗುತ್ತದೆ',
      'logout_confirmation': 'ನೀವು ಖಚಿತವಾಗಿ ಲಾಗೌಟ್ ಮಾಡಲು ಬಯಸುತ್ತೀರಾ?',
      'cancel': 'ರದ್ದುಮಾಡಿ',
      'logout_failed': 'ಲಾಗೌಟ್ ವಿಫಲವಾಗಿದೆ',
      'logging_out': 'ಲಾಗೌಟ್ ಆಗುತ್ತಿದೆ...',
    },
    'ta': {
      'more_options': 'மேலும் விருப்பங்கள்',
      'logout': 'வெளியேறு',
      'progress_saved': 'உங்கள் முன்னேற்றம் சேமிக்கப்படும்',
      'logout_confirmation': 'நீங்கள் உறுதியாக வெளியேற விரும்புகிறீர்களா?',
      'cancel': 'ரத்துசெய்',
      'logout_failed': 'வெளியேற தவறியது',
      'logging_out': 'வெளியேறுகிறது...',
    },
    'mr': {
      'more_options': 'अधिक पर्याय',
      'logout': 'लॉगआउट',
      'progress_saved': 'तुमची प्रगती जतन केली जाईल',
      'logout_confirmation': 'तुम्हाला खात्रीने लॉगआउट करायचे आहे का?',
      'cancel': 'रद्द करा',
      'logout_failed': 'लॉगआउट अयशस्वी',
      'logging_out': 'लॉगआउट होत आहे...',
    },
    'bn': {
      'more_options': 'আরও বিকল্প',
      'logout': 'লগআউট',
      'progress_saved': 'আপনার অগ্রগতি সংরক্ষণ করা হবে',
      'logout_confirmation': 'আপনি কি নিশ্চিত লগআউট করতে চান?',
      'cancel': 'বাতিল করুন',
      'logout_failed': 'লগআউট ব্যর্থ হয়েছে',
      'logging_out': 'লগআউট হচ্ছে...',
    },
    'ml': {
      'more_options': 'കൂടുതൽ ഓപ്ഷനുകൾ',
      'logout': 'ലോഗൗട്ട്',
      'progress_saved': 'നിങ്ങളുടെ പുരോഗതി സേവ് ചെയ്യും',
      'logout_confirmation': 'നിങ്ങൾക്ക് ഉറപ്പായും ലോഗൗട്ട് ചെയ്യണോ?',
      'cancel': 'റദ്ദാക്കുക',
      'logout_failed': 'ലോഗൗട്ട് പരാജയപ്പെട്ടു',
      'logging_out': 'ലോഗൗട്ട് ചെയ്യുന്നു...',
    },
  };

  static void show(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Load translations before showing
    _loadTranslations().then((_) {
      _showBottomSheet(context, isDark);
    });
  }

  static void _showBottomSheet(BuildContext context, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext bottomSheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header section
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _translate('more_options', 'More options'),
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.close,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        onPressed: () => Navigator.pop(bottomSheetContext),
                      ),
                    ],
                  ),
                ),

                // Subtle Divider
                Divider(
                  color: isDark ? Colors.white12 : Colors.grey.shade200,
                  thickness: 1,
                  height: 1,
                ),
                const SizedBox(height: 24),

                // Logout Card
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      Navigator.pop(bottomSheetContext);
                      _showLogoutConfirmation(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? Colors.white12 : Colors.grey.shade200,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          // Circular Power Icon container
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF2A2A2C) : Colors.grey.shade100,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.power_settings_new,
                              color: Color(0xFF00C853),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 16),

                          // Text Column
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _translate('logout', 'Logout'),
                                  style: TextStyle(
                                    color: isDark ? Colors.white : Colors.black87,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _translate('progress_saved', 'Your progress will be saved'),
                                  style: TextStyle(
                                    color: isDark ? Colors.white54 : Colors.grey.shade600,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Right Chevron Icon
                          Icon(
                            Icons.chevron_right,
                            color: isDark ? Colors.white : Colors.black87,
                            size: 24,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<void> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentLanguage = prefs.getString(PrefKeys.selectedLanguage) ?? 'en';

      // Try to load from SharedPreferences first
      final savedTranslations = prefs.getString(PrefKeys.translations);
      print('📱 MoreOptionsSheet: Current language = $_currentLanguage');
      print('📱 MoreOptionsSheet: Saved translations length = ${savedTranslations?.length ?? 0}');

      if (savedTranslations != null && savedTranslations.isNotEmpty) {
        try {
          final decoded = json.decode(savedTranslations);
          if (decoded is Map<String, dynamic>) {
            _translations = Map<String, String>.from(decoded);

            // Check if we have all required keys
            final requiredKeys = ['more_options', 'logout', 'progress_saved', 'logout_confirmation', 'cancel'];
            bool hasAllKeys = true;
            for (var key in requiredKeys) {
              if (!_translations!.containsKey(key) || _translations![key]!.isEmpty) {
                hasAllKeys = false;
                break;
              }
            }

            if (hasAllKeys) {
              print('✅ MoreOptionsSheet: Loaded ${_translations?.length} translations from SharedPreferences');
              print('📝 more_options: ${_translations?['more_options']}');
              print('📝 logout: ${_translations?['logout']}');
              print('📝 cancel: ${_translations?['cancel']}');
              return;
            } else {
              print('⚠️ MoreOptionsSheet: Missing required keys, using fallback');
            }
          }
        } catch (e) {
          print('❌ MoreOptionsSheet: Parse error: $e');
        }
      }

      // Use fallback translations
      _translations = _fallbackTranslations[_currentLanguage] ?? _fallbackTranslations['en'];
      print('✅ MoreOptionsSheet: Using fallback translations for $_currentLanguage');
      print('📝 more_options: ${_translations?['more_options']}');
      print('📝 logout: ${_translations?['logout']}');
      print('📝 cancel: ${_translations?['cancel']}');

    } catch (e) {
      print('❌ MoreOptionsSheet: Error loading translations: $e');
      _translations = _fallbackTranslations['en'];
    }
  }

  static String _translate(String key, String fallback) {
    // If English, return fallback
    if (_currentLanguage == 'en') return fallback;

    // Try to get from translations
    if (_translations != null && _translations!.containsKey(key)) {
      final value = _translations![key]!;
      if (value.isNotEmpty) {
        return value;
      }
    }

    // If not found, return fallback
    return fallback;
  }

  static void _showLogoutConfirmation(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Ensure translations are loaded before showing dialog
    _loadTranslations().then((_) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              _translate('logout', 'Logout'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            content: Text(
              _translate('logout_confirmation', 'Are you sure you want to logout?'),
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: Text(
                  _translate('cancel', 'Cancel'),
                  style: TextStyle(
                    color: isDark ? Colors.white70 : Colors.grey,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await _performLogout(context);
                },
                child: Text(
                  _translate('logout', 'Logout'),
                  style: const TextStyle(
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          );
        },
      );
    });
  }

  static Future<void> _performLogout(BuildContext context) async {
    try {
      _showLoadingDialog(context);
      await AuthService.logout();

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('reg_screen');
      await prefs.remove('reg_phone');
      await prefs.remove('reg_vehicle');
      await prefs.remove('reg_city');
      await prefs.remove('reg_storeData');
      await prefs.remove('pan_data');
      await prefs.remove('pan_image_path');
      await prefs.remove('document_front_path');
      await prefs.remove('document_back_path');
      await prefs.remove('face_image_path');

      if (context.mounted) {
        Navigator.pop(context);
      }

      if (context.mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/login',
              (route) => false,
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_translate('logout_failed', 'Logout failed')}: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  static void _showLoadingDialog(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
          content: Row(
            children: [
              const CircularProgressIndicator(
                color: Color(0xFF00C853),
              ),
              const SizedBox(width: 16),
              Text(
                _translate('logging_out', 'Logging out...'),
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}