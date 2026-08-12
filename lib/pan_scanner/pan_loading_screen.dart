// pan_loading_screen.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/pref_keys.dart';

class PanLoadingScreen extends StatefulWidget {
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  const PanLoadingScreen({
    super.key,
    required this.onComplete,
    required this.onCancel,
  });

  @override
  State<PanLoadingScreen> createState() => _PanLoadingScreenState();
}

class _PanLoadingScreenState extends State<PanLoadingScreen> {
  bool _isCancelled = false;
  Map<String, String>? _translations;
  bool _isLoaded = false;
  String _currentLanguage = 'en';

  // Fallback translations for ALL 8 languages
  final Map<String, Map<String, String>> _fallbackTranslations = {
    'en': {
      'processing': 'Processing',
      'extracting_pan': 'Extracting PAN details...',
      'please_wait_processing': 'Please wait while we process your image',
      'checking_quality': 'Checking image quality',
      'detecting_pan': 'Detecting PAN card',
      'extracting_text': 'Extracting text',
      'validating_info': 'Validating information',
      'cancel': 'Cancel',
    },
    'hi': {
      'processing': 'प्रोसेसिंग',
      'extracting_pan': 'पैन विवरण निकाला जा रहा है...',
      'please_wait_processing': 'कृपया प्रतीक्षा करें जब हम आपकी छवि को प्रोसेस कर रहे हैं',
      'checking_quality': 'छवि गुणवत्ता की जाँच की जा रही है',
      'detecting_pan': 'पैन कार्ड का पता लगाया जा रहा है',
      'extracting_text': 'टेक्स्ट निकाला जा रहा है',
      'validating_info': 'जानकारी की पुष्टि की जा रही है',
      'cancel': 'रद्द करें',
    },
    'te': {
      'processing': 'ప్రాసెసింగ్',
      'extracting_pan': 'పాన్ వివరాలను సేకరిస్తోంది...',
      'please_wait_processing': 'దయచేసి వేచి ఉండండి, మేము మీ ఇమేజ్ని ప్రాసెస్ చేస్తున్నాము',
      'checking_quality': 'ఇమేజ్ నాణ్యతను తనిఖీ చేస్తోంది',
      'detecting_pan': 'పాన్ కార్డ్ను గుర్తిస్తోంది',
      'extracting_text': 'టెక్స్ట్ను సేకరిస్తోంది',
      'validating_info': 'సమాచారాన్ని ధృవీకరిస్తోంది',
      'cancel': 'రద్దు చేయి',
    },
    'kn': {
      'processing': 'ಪ್ರಕ್ರಿಯೆಗೊಳಿಸಲಾಗುತ್ತಿದೆ',
      'extracting_pan': 'PAN ವಿವರಗಳನ್ನು ಹೊರತೆಗೆಯಲಾಗುತ್ತಿದೆ...',
      'please_wait_processing': 'ದಯವಿಟ್ಟು ನಿರೀಕ್ಷಿಸಿ, ನಿಮ್ಮ ಚಿತ್ರವನ್ನು ಪ್ರಕ್ರಿಯೆಗೊಳಿಸಲಾಗುತ್ತಿದೆ',
      'checking_quality': 'ಚಿತ್ರದ ಗುಣಮಟ್ಟವನ್ನು ಪರಿಶೀಲಿಸಲಾಗುತ್ತಿದೆ',
      'detecting_pan': 'PAN ಕಾರ್ಡ್ ಪತ್ತೆ ಮಾಡಲಾಗುತ್ತಿದೆ',
      'extracting_text': 'ಪಠ್ಯವನ್ನು ಹೊರತೆಗೆಯಲಾಗುತ್ತಿದೆ',
      'validating_info': 'ಮಾಹಿತಿಯನ್ನು ಪರಿಶೀಲಿಸಲಾಗುತ್ತಿದೆ',
      'cancel': 'ರದ್ದುಮಾಡಿ',
    },
    'ta': {
      'processing': 'செயலாக்கம்',
      'extracting_pan': 'PAN விவரங்களை பிரித்தெடுக்கிறது...',
      'please_wait_processing': 'தயவுசெய்து காத்திருக்கவும், உங்கள் படத்தை செயலாக்குகிறோம்',
      'checking_quality': 'படத்தின் தரத்தை சரிபார்க்கிறது',
      'detecting_pan': 'PAN அட்டையை கண்டறிகிறது',
      'extracting_text': 'உரையை பிரித்தெடுக்கிறது',
      'validating_info': 'தகவலை சரிபார்க்கிறது',
      'cancel': 'ரத்துசெய்',
    },
    'mr': {
      'processing': 'प्रक्रिया करत आहे',
      'extracting_pan': 'PAN तपशील काढत आहे...',
      'please_wait_processing': 'कृपया प्रतीक्षा करा, आम्ही तुमची प्रतिमा प्रक्रिया करत आहोत',
      'checking_quality': 'प्रतिमा गुणवत्ता तपासत आहे',
      'detecting_pan': 'PAN कार्ड शोधत आहे',
      'extracting_text': 'मजकूर काढत आहे',
      'validating_info': 'माहिती सत्यापित करत आहे',
      'cancel': 'रद्द करा',
    },
    'bn': {
      'processing': 'প্রক্রিয়াকরণ',
      'extracting_pan': 'PAN বিবরণ বের করা হচ্ছে...',
      'please_wait_processing': 'অনুগ্রহ করে অপেক্ষা করুন, আমরা আপনার ছবি প্রক্রিয়া করছি',
      'checking_quality': 'ছবির মান পরীক্ষা করা হচ্ছে',
      'detecting_pan': 'PAN কার্ড শনাক্ত করা হচ্ছে',
      'extracting_text': 'টেক্সট বের করা হচ্ছে',
      'validating_info': 'তথ্য যাচাই করা হচ্ছে',
      'cancel': 'বাতিল করুন',
    },
    'ml': {
      'processing': 'പ്രോസസ്സിംഗ്',
      'extracting_pan': 'PAN വിശദാംശങ്ങൾ എക്സ്ട്രാക്റ്റുചെയ്യുന്നു...',
      'please_wait_processing': 'ദയവായി കാത്തിരിക്കുക, ഞങ്ങൾ നിങ്ങളുടെ ഇമേജ് പ്രോസസ്സ് ചെയ്യുന്നു',
      'checking_quality': 'ഇമേജ് ഗുണനിലവാരം പരിശോധിക്കുന്നു',
      'detecting_pan': 'PAN കാർഡ് കണ്ടെത്തുന്നു',
      'extracting_text': 'ടെക്സ്റ്റ് എക്സ്ട്രാക്റ്റുചെയ്യുന്നു',
      'validating_info': 'വിവരങ്ങൾ സാധൂകരിക്കുന്നു',
      'cancel': 'റദ്ദാക്കുക',
    },
  };

  @override
  void initState() {
    super.initState();
    _loadLanguageAndTranslations();
    // Start processing after a short delay
    Future.delayed(const Duration(milliseconds: 500), () {
      if (!_isCancelled && mounted) {
        widget.onComplete();
      }
    });
  }

  Future<void> _loadLanguageAndTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString(PrefKeys.selectedLanguage) ?? 'en';
      _currentLanguage = lang;

      // First try to load saved translations from SharedPreferences
      final savedTranslations = prefs.getString(PrefKeys.translations);

      if (savedTranslations != null && savedTranslations.isNotEmpty) {
        try {
          final decoded = json.decode(savedTranslations);
          if (decoded is Map<String, dynamic>) {
            // Check if we have all required keys
            final keys = ['processing', 'extracting_pan', 'please_wait_processing',
              'checking_quality', 'detecting_pan', 'extracting_text',
              'validating_info', 'cancel'];

            bool hasAllKeys = true;
            for (var key in keys) {
              if (!decoded.containsKey(key)) {
                hasAllKeys = false;
                break;
              }
            }

            if (hasAllKeys) {
              setState(() {
                _translations = Map<String, String>.from(decoded);
                _isLoaded = true;
              });
              print('✅ Loaded ${_translations?.length} translations from SharedPreferences');
              return;
            }
          }
        } catch (e) {
          print('❌ Parse error: $e');
        }
      }

      // If no saved translations or missing keys, use fallback for the language
      if (_fallbackTranslations.containsKey(_currentLanguage)) {
        setState(() {
          _translations = _fallbackTranslations[_currentLanguage];
          _isLoaded = true;
        });
        print('✅ Using fallback translations for $_currentLanguage');
      } else {
        // Default to English
        setState(() {
          _translations = _fallbackTranslations['en'];
          _isLoaded = true;
        });
        print('✅ Using English fallback translations');
      }
    } catch (e) {
      print('❌ Error loading translations: $e');
      // Fallback to English
      setState(() {
        _translations = _fallbackTranslations['en'];
        _isLoaded = true;
      });
    }
  }

  String _translate(String key, String fallback) {
    if (_translations != null && _translations!.containsKey(key)) {
      final value = _translations![key]!;
      if (value.isNotEmpty) return value;
    }

    // If translation not found in current language, try English fallback
    if (_currentLanguage != 'en' && _fallbackTranslations.containsKey('en')) {
      final enFallback = _fallbackTranslations['en'];
      if (enFallback != null && enFallback.containsKey(key)) {
        return enFallback[key]!;
      }
    }

    return fallback;
  }

  void _handleCancel() {
    setState(() => _isCancelled = true);
    widget.onCancel();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoaded) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF00C853)),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDark ? const Color(0xFF121212) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;

    // Get translated texts
    final processing = _translate('processing', 'Processing');
    final extractingPan = _translate('extracting_pan', 'Extracting PAN details...');
    final pleaseWait = _translate('please_wait_processing', 'Please wait while we process your image');
    final checkingQuality = _translate('checking_quality', 'Checking image quality');
    final detectingPan = _translate('detecting_pan', 'Detecting PAN card');
    final extractingText = _translate('extracting_text', 'Extracting text');
    final validatingInfo = _translate('validating_info', 'Validating information');
    final cancel = _translate('cancel', 'Cancel');

    print('🌐 Language: $_currentLanguage');
    print('📝 processing: $processing');
    print('📝 extracting_pan: $extractingPan');

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        elevation: 0,
        title: Text(
          processing,
          style: const TextStyle(color: Colors.white),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: _handleCancel,
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 60,
              height: 60,
              child: CircularProgressIndicator(
                color: Color(0xFF00C853),
                strokeWidth: 4,
              ),
            ),
            const SizedBox(height: 32),

            Text(
              extractingPan,
              style: TextStyle(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),

            Text(
              pleaseWait,
              style: TextStyle(
                color: textColor.withOpacity(0.7),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 48),

            // Progress steps
            _buildProgressStep(0, checkingQuality),
            _buildProgressStep(1, detectingPan),
            _buildProgressStep(2, extractingText),
            _buildProgressStep(3, validatingInfo),

            const SizedBox(height: 32),

            TextButton(
              onPressed: _handleCancel,
              child: Text(
                cancel,
                style: TextStyle(
                  color: Colors.grey[400],
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressStep(int index, String label) {
    final isActive = index < 4;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? const Color(0xFF00C853) : Colors.grey.shade300,
            ),
            child: Center(
              child: isActive
                  ? const CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2,
              )
                  : const Icon(
                Icons.check,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: isActive ? Colors.white : Colors.grey,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}