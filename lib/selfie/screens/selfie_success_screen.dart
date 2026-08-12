import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tryeatdelivery/constants/pref_keys.dart';

class SelfieSuccessScreen extends StatefulWidget {
  final String imagePath;

  const SelfieSuccessScreen({super.key, required this.imagePath});

  @override
  State<SelfieSuccessScreen> createState() => _SelfieSuccessScreenState();
}

class _SelfieSuccessScreenState extends State<SelfieSuccessScreen> {
  Map<String, String>? _translations;
  String _currentLanguage = 'en';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTranslations();
  }

  Future<void> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentLanguage = prefs.getString(PrefKeys.selectedLanguage) ?? 'en';

      print('🟢 SelfieSuccessScreen: Current language = $_currentLanguage');

      final savedTranslations = prefs.getString(PrefKeys.translations);
      if (savedTranslations != null && savedTranslations.isNotEmpty) {
        try {
          final decoded = json.decode(savedTranslations);
          if (decoded is Map<String, dynamic>) {
            final Map<String, String> loadedTranslations = Map<String, String>.from(decoded);

            // Check for required keys
            final requiredKeys = [
              'selfie_verified_successfully',
              'identity_authenticated',
              'continue',
              'photo_submitted',
              'selfie_submitted_successfully',
              'take_selfie',
              'retake',
            ];

            bool hasAllKeys = true;
            for (var key in requiredKeys) {
              if (!loadedTranslations.containsKey(key) || loadedTranslations[key]!.isEmpty) {
                hasAllKeys = false;
                print('⚠️ Missing key: $key');
                break;
              }
            }

            if (hasAllKeys) {
              setState(() {
                _translations = loadedTranslations;
                _isLoading = false;
              });
              print('✅ SelfieSuccessScreen: Loaded translations from SharedPreferences');
              print('📝 selfie_verified_successfully: ${_translations?['selfie_verified_successfully']}');
              return;
            }
          }
        } catch (e) {
          print('❌ SelfieSuccessScreen: Error parsing translations: $e');
        }
      }

      // Use fallback translations
      print('🟡 SelfieSuccessScreen: Using fallback translations');
      setState(() {
        _translations = _getFallbackTranslations(_currentLanguage);
        _isLoading = false;
      });
    } catch (e) {
      print('❌ SelfieSuccessScreen: Error loading translations: $e');
      setState(() {
        _translations = _getFallbackTranslations('en');
        _isLoading = false;
      });
    }
  }

  Map<String, String> _getFallbackTranslations(String lang) {
    final fallbacks = {
      'en': {
        'selfie_verified_successfully': 'Selfie Verified Successfully',
        'identity_authenticated': 'Your identity has been authenticated\nand uploaded securely.',
        'continue': 'Continue',
        'photo_submitted': 'Photo submitted',
        'selfie_submitted_successfully': 'Selfie submitted successfully',
        'take_selfie': 'Take selfie',
        'retake': 'Retake',
      },
      'hi': {
        'selfie_verified_successfully': 'सेल्फी सफलतापूर्वक सत्यापित',
        'identity_authenticated': 'आपकी पहचान प्रमाणित की गई है\nऔर सुरक्षित रूप से अपलोड की गई है।',
        'continue': 'जारी रखें',
        'photo_submitted': 'फोटो सबमिट की गई',
        'selfie_submitted_successfully': 'सेल्फी सफलतापूर्वक सबमिट की गई',
        'take_selfie': 'सेल्फी लें',
        'retake': 'पुनः लें',
      },
      'te': {
        'selfie_verified_successfully': 'సెల్ఫీ విజయవంతంగా ధృవీకరించబడింది',
        'identity_authenticated': 'మీ గుర్తింపు ధృవీకరించబడింది\nమరియు సురక్షితంగా అప్లోడ్ చేయబడింది.',
        'continue': 'కొనసాగించండి',
        'photo_submitted': 'ఫోటో సమర్పించబడింది',
        'selfie_submitted_successfully': 'సెల్ఫీ విజయవంతంగా సమర్పించబడింది',
        'take_selfie': 'సెల్ఫీ తీయండి',
        'retake': 'మళ్ళీ తీయండి',
      },
      'kn': {
        'selfie_verified_successfully': 'ಸೆಲ್ಫಿ ಯಶಸ್ವಿಯಾಗಿ ಪರಿಶೀಲಿಸಲಾಗಿದೆ',
        'identity_authenticated': 'ನಿಮ್ಮ ಗುರುತನ್ನು ದೃಢೀಕರಿಸಲಾಗಿದೆ\nಮತ್ತು ಸುರಕ್ಷಿತವಾಗಿ ಅಪ್ಲೋಡ್ ಮಾಡಲಾಗಿದೆ.',
        'continue': 'ಮುಂದುವರಿಸಿ',
        'photo_submitted': 'ಫೋಟೋ ಸಲ್ಲಿಸಲಾಗಿದೆ',
        'selfie_submitted_successfully': 'ಸೆಲ್ಫಿ ಯಶಸ್ವಿಯಾಗಿ ಸಲ್ಲಿಸಲಾಗಿದೆ',
        'take_selfie': 'ಸೆಲ್ಫಿ ತೆಗೆದುಕೊಳ್ಳಿ',
        'retake': 'ಮರು ತೆಗೆದುಕೊಳ್ಳಿ',
      },
      'ta': {
        'selfie_verified_successfully': 'செல்ஃபி வெற்றிகரமாக சரிபார்க்கப்பட்டது',
        'identity_authenticated': 'உங்கள் அடையாளம் உறுதிப்படுத்தப்பட்டுள்ளது\nமற்றும் பாதுகாப்பாக பதிவேற்றப்பட்டுள்ளது.',
        'continue': 'தொடரவும்',
        'photo_submitted': 'புகைப்படம் சமர்ப்பிக்கப்பட்டது',
        'selfie_submitted_successfully': 'செல்ஃபி வெற்றிகரமாக சமர்ப்பிக்கப்பட்டது',
        'take_selfie': 'செல்ஃபி எடுக்கவும்',
        'retake': 'மீண்டும் எடுக்கவும்',
      },
      'mr': {
        'selfie_verified_successfully': 'सेल्फी यशस्वीरित्या सत्यापित',
        'identity_authenticated': 'तुमची ओळख प्रमाणित केली गेली आहे\nआणि सुरक्षितपणे अपलोड केली गेली आहे.',
        'continue': 'सुरू ठेवा',
        'photo_submitted': 'फोटो सबमिट केली',
        'selfie_submitted_successfully': 'सेल्फी यशस्वीरित्या सबमिट केली',
        'take_selfie': 'सेल्फी घ्या',
        'retake': 'पुन्हा घ्या',
      },
      'bn': {
        'selfie_verified_successfully': 'সেলফি সফলভাবে যাচাই করা হয়েছে',
        'identity_authenticated': 'আপনার পরিচয় প্রমাণিত হয়েছে\nএবং নিরাপদে আপলোড করা হয়েছে।',
        'continue': 'চালিয়ে যান',
        'photo_submitted': 'ছবি জমা দেওয়া হয়েছে',
        'selfie_submitted_successfully': 'সেলফি সফলভাবে জমা দেওয়া হয়েছে',
        'take_selfie': 'সেলফি নিন',
        'retake': 'পুনরায় নিন',
      },
      'ml': {
        'selfie_verified_successfully': 'സെൽഫി വിജയകരമായി പരിശോധിച്ചു',
        'identity_authenticated': 'നിങ്ങളുടെ ഐഡന്റിറ്റി ആധികാരികമാക്കി\nസുരക്ഷിതമായി അപ്ലോഡ് ചെയ്തു.',
        'continue': 'തുടരുക',
        'photo_submitted': 'ഫോട്ടോ സമർപ്പിച്ചു',
        'selfie_submitted_successfully': 'സെൽഫി വിജയകരമായി സമർപ്പിച്ചു',
        'take_selfie': 'സെൽഫി എടുക്കുക',
        'retake': 'വീണ്ടും എടുക്കുക',
      },
    };
    return fallbacks[lang] ?? fallbacks['en']!;
  }

  String _translate(String key, String fallback) {
    if (_translations != null && _translations!.containsKey(key)) {
      final value = _translations![key]!;
      if (value.isNotEmpty) {
        return value;
      }
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF00C853),
          ),
        ),
      );
    }

    final title = _translate('selfie_verified_successfully', 'Selfie Verified Successfully');
    final message = _translate('identity_authenticated', 'Your identity has been authenticated\nand uploaded securely.');
    final continueText = _translate('continue', 'Continue');

    print('🟢 SelfieSuccessScreen: Title = "$title", Language = $_currentLanguage');

    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF00C853), width: 3),
                image: DecorationImage(
                  image: FileImage(File(widget.imagePath)),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Lottie.network(
              'https://assets9.lottiefiles.com/packages/lf20_lk80fpsm.json',
              width: 140,
              height: 140,
              repeat: false,
            ),
            const SizedBox(height: 24),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFF00C853),
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 48),
            SizedBox(
              width: MediaQuery.of(context).size.width * 0.8,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.popUntil(context, (route) => route.isFirst);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00C853),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                  continueText,
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}