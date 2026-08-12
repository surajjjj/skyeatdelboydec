import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../../models/pan_card_data.dart';
import '../pan_verify_details_screen.dart';

class PanPreviewScreen extends StatefulWidget {
  final PanCardData panData;
  final File imageFile;
  final void Function(PanCardData) onSubmit;
  final VoidCallback onRetake;

  const PanPreviewScreen({
    super.key,
    required this.panData,
    required this.imageFile,
    required this.onSubmit,
    required this.onRetake,
  });

  @override
  State<PanPreviewScreen> createState() => _PanPreviewScreenState();
}

class _PanPreviewScreenState extends State<PanPreviewScreen> {
  // Translation variables
  Map<String, String>? _translations;
  String _currentLanguage = 'en';
  bool _translationsLoaded = false;

  // Fallback translations for ALL 8 languages
  final Map<String, Map<String, String>> _fallbackTranslations = {
    'en': {
      'verify_pan_details': 'Verify PAN details',
      'is_document_easy_to_read': 'Is your document easy to read?',
      'make_sure_text_clear': 'Please make sure the text is clear and your entire document is visible',
      'retake': 'Retake',
      'submit': 'Submit',
      'pan_details_saved': 'PAN details saved successfully!',
      'error_saving_pan': 'Error saving PAN details: ',
    },
    'hi': {
      'verify_pan_details': 'पैन विवरण सत्यापित करें',
      'is_document_easy_to_read': 'क्या आपका दस्तावेज़ पढ़ने में आसान है?',
      'make_sure_text_clear': 'कृपया सुनिश्चित करें कि पाठ स्पष्ट है और आपका पूरा दस्तावेज़ दिखाई दे रहा है',
      'retake': 'पुनः लें',
      'submit': 'सबमिट करें',
      'pan_details_saved': 'पैन विवरण सफलतापूर्वक सहेजा गया!',
      'error_saving_pan': 'पैन विवरण सहेजने में त्रुटि: ',
    },
    'te': {
      'verify_pan_details': 'PAN వివరాలను ధృవీకరించండి',
      'is_document_easy_to_read': 'మీ డాక్యుమెంట్ చదవడానికి సులభంగా ఉందా?',
      'make_sure_text_clear': 'దయచేసి టెక్స్ట్ స్పష్టంగా ఉందని మరియు మీ మొత్తం డాక్యుమెంట్ కనిపిస్తుందని నిర్ధారించుకోండి',
      'retake': 'మళ్ళీ తీయండి',
      'submit': 'సమర్పించండి',
      'pan_details_saved': 'PAN వివరాలు విజయవంతంగా సేవ్ చేయబడ్డాయి!',
      'error_saving_pan': 'PAN వివరాలను సేవ్ చేయడంలో లోపం: ',
    },
    'kn': {
      'verify_pan_details': 'PAN ವಿವರಗಳನ್ನು ಪರಿಶೀಲಿಸಿ',
      'is_document_easy_to_read': 'ನಿಮ್ಮ ಡಾಕ್ಯುಮೆಂಟ್ ಓದಲು ಸುಲಭವಾಗಿದೆಯೇ?',
      'make_sure_text_clear': 'ದಯವಿಟ್ಟು ಪಠ್ಯವು ಸ್ಪಷ್ಟವಾಗಿದೆ ಮತ್ತು ನಿಮ್ಮ ಸಂಪೂರ್ಣ ಡಾಕ್ಯುಮೆಂಟ್ ಗೋಚರಿಸುತ್ತದೆ ಎಂದು ಖಚಿತಪಡಿಸಿಕೊಳ್ಳಿ',
      'retake': 'ಮರು ತೆಗೆದುಕೊಳ್ಳಿ',
      'submit': 'ಸಲ್ಲಿಸಿ',
      'pan_details_saved': 'PAN ವಿವರಗಳನ್ನು ಯಶಸ್ವಿಯಾಗಿ ಉಳಿಸಲಾಗಿದೆ!',
      'error_saving_pan': 'PAN ವಿವರಗಳನ್ನು ಉಳಿಸುವಲ್ಲಿ ದೋಷ: ',
    },
    'ta': {
      'verify_pan_details': 'PAN விவரங்களை சரிபார்க்கவும்',
      'is_document_easy_to_read': 'உங்கள் ஆவணம் படிக்க எளிதானதா?',
      'make_sure_text_clear': 'தயவுசெய்து உரை தெளிவாக இருப்பதையும் உங்கள் முழு ஆவணமும் தெரிவதையும் உறுதிப்படுத்தவும்',
      'retake': 'மீண்டும் எடுக்கவும்',
      'submit': 'சமர்ப்பிக்கவும்',
      'pan_details_saved': 'PAN விவரங்கள் வெற்றிகரமாக சேமிக்கப்பட்டன!',
      'error_saving_pan': 'PAN விவரங்களை சேமிப்பதில் பிழை: ',
    },
    'mr': {
      'verify_pan_details': 'PAN तपशील सत्यापित करा',
      'is_document_easy_to_read': 'तुमचा दस्तऐवज वाचायला सोपा आहे का?',
      'make_sure_text_clear': 'कृपया मजकूर स्पष्ट आहे आणि तुमचा संपूर्ण दस्तऐवज दृश्यमान आहे याची खात्री करा',
      'retake': 'पुन्हा घ्या',
      'submit': 'सबमिट करा',
      'pan_details_saved': 'PAN तपशील यशस्वीरित्या जतन केले!',
      'error_saving_pan': 'PAN तपशील जतन करताना त्रुटी: ',
    },
    'bn': {
      'verify_pan_details': 'PAN বিবরণ যাচাই করুন',
      'is_document_easy_to_read': 'আপনার ডকুমেন্ট পড়তে সহজ?',
      'make_sure_text_clear': 'অনুগ্রহ করে নিশ্চিত করুন যে টেক্সট পরিষ্কার এবং আপনার সম্পূর্ণ ডকুমেন্ট দৃশ্যমান',
      'retake': 'পুনরায় নিন',
      'submit': 'জমা দিন',
      'pan_details_saved': 'PAN বিবরণ সফলভাবে সংরক্ষণ করা হয়েছে!',
      'error_saving_pan': 'PAN বিবরণ সংরক্ষণে ত্রুটি: ',
    },
    'ml': {
      'verify_pan_details': 'PAN വിശദാംശങ്ങൾ പരിശോധിക്കുക',
      'is_document_easy_to_read': 'നിങ്ങളുടെ ഡോക്യുമെന്റ് വായിക്കാൻ എളുപ്പമാണോ?',
      'make_sure_text_clear': 'ദയവായി ടെക്സ്റ്റ് വ്യക്തമാണെന്നും നിങ്ങളുടെ മുഴുവൻ ഡോക്യുമെന്റും ദൃശ്യമാണെന്നും ഉറപ്പാക്കുക',
      'retake': 'വീണ്ടും എടുക്കുക',
      'submit': 'സമർപ്പിക്കുക',
      'pan_details_saved': 'PAN വിശദാംശങ്ങൾ വിജയകരമായി സംരക്ഷിച്ചു!',
      'error_saving_pan': 'PAN വിശദാംശങ്ങൾ സംരക്ഷിക്കുന്നതിൽ പിശക്: ',
    },
  };

  @override
  void initState() {
    super.initState();
    _loadTranslations();
  }

  // Load translations from SharedPreferences or use fallback
  Future<void> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString('selected_language') ?? 'en';
      _currentLanguage = lang;

      final savedTranslations = prefs.getString('translations');

      if (savedTranslations != null && savedTranslations.isNotEmpty) {
        try {
          final decoded = json.decode(savedTranslations);
          if (decoded is Map<String, dynamic>) {
            // Check if we have the required keys
            final keys = ['verify_pan_details', 'is_document_easy_to_read', 'make_sure_text_clear', 'retake', 'submit'];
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
                _translationsLoaded = true;
              });
              print('✅ PanPreview: Loaded translations from SharedPreferences');
              return;
            }
          }
        } catch (e) {
          print('❌ PanPreview: Parse error: $e');
        }
      }

      // Use fallback translations
      if (_fallbackTranslations.containsKey(_currentLanguage)) {
        setState(() {
          _translations = _fallbackTranslations[_currentLanguage];
          _translationsLoaded = true;
        });
        print('✅ PanPreview: Using fallback translations for $_currentLanguage');
      } else {
        setState(() {
          _translations = _fallbackTranslations['en'];
          _translationsLoaded = true;
        });
        print('✅ PanPreview: Using English fallback translations');
      }
    } catch (e) {
      print('❌ PanPreview: Error loading translations: $e');
      setState(() {
        _translations = _fallbackTranslations['en'];
        _translationsLoaded = true;
      });
    }
  }

  // Helper method to get translated text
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

  @override
  Widget build(BuildContext context) {
    if (!_translationsLoaded) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }

    // Get translated texts
    final verifyPanDetails = _translate('verify_pan_details', 'Verify PAN details');
    final isDocumentEasyToRead = _translate('is_document_easy_to_read', 'Is your document easy to read?');
    final makeSureTextClear = _translate('make_sure_text_clear', 'Please make sure the text is clear and your entire document is visible');
    final retake = _translate('retake', 'Retake');
    final submit = _translate('submit', 'Submit');

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: Text(
          verifyPanDetails,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            Navigator.pop(context);
            widget.onRetake();
          },
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: AspectRatio(
                  aspectRatio: 1.58,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white24, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.file(
                      widget.imageFile,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Color(0xFF2C2C2E),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isDocumentEasyToRead,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  makeSureTextClear,
                  style: const TextStyle(color: Colors.white70, fontSize: 15),
                ),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onRetake();
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          side: const BorderSide(color: Colors.white),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: Text(
                          retake,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) => PanVerifyDetailsScreen(
                                panData: widget.panData,
                                imageFile: widget.imageFile,
                                onRetake: () {
                                  Navigator.popUntil(context, (route) => route.isFirst);
                                },
                                onNext: (finalData) async {
                                  await _savePanDataToServer(finalData, widget.imageFile, context);
                                  Navigator.popUntil(context, (route) => route.isFirst);
                                },
                              ),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          submit,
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
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // INTERNAL LOGIC - UNCHANGED
  Future<void> _savePanDataToServer(PanCardData panData, File imageFile, BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final deliveryBoyId = prefs.getInt('delivery_boy_id') ?? 1;

      final imagePath = await _uploadPanImage(imageFile, deliveryBoyId);
      await _updateDeliveryBoyPanData(deliveryBoyId, panData, imagePath);

      final successMessage = _translate('pan_details_saved', 'PAN details saved successfully!');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(successMessage),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      final errorMessage = _translate('error_saving_pan', 'Error saving PAN details: ');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$errorMessage$e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<String> _uploadPanImage(File imageFile, int deliveryBoyId) async {
    final uri = Uri.parse('https://your-domain.com/upload_pan_image.php');

    final request = http.MultipartRequest('POST', uri);
    request.files.add(
      await http.MultipartFile.fromPath(
        'pan_image',
        imageFile.path,
        filename: 'pan_${deliveryBoyId}_${DateTime.now().millisecondsSinceEpoch}.jpg',
      ),
    );
    request.fields['delivery_boy_id'] = deliveryBoyId.toString();

    final response = await request.send();
    final responseBody = await response.stream.bytesToString();
    final jsonResponse = json.decode(responseBody);

    if (jsonResponse['status'] == 'success') {
      return jsonResponse['image_path'] ?? '';
    }
    return '';
  }

  Future<void> _updateDeliveryBoyPanData(int deliveryBoyId, PanCardData panData, String imagePath) async {
    final uri = Uri.parse('https://your-domain.com/api.php?table=delivery_boys');

    final response = await http.put(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'id': deliveryBoyId,
        'pan_number': panData.panNumber,
        'pan_name': panData.fullName,
        'pan_dob': panData.dob,
        'pan_father_name': panData.fatherName,
        'pan_image_path': imagePath,
        'pan_verified': 1,
        'pan_submitted_at': DateTime.now().toIso8601String(),
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to update PAN data');
    }
  }
}