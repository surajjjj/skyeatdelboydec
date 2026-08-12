import 'dart:io';
import 'dart:convert';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/pref_keys.dart';
import '../services/face_detector_service.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

// Update enum to use keys instead of hardcoded messages
enum FaceInstruction {
  detecting('detecting_face'),
  noFace('face_not_detected'),
  multipleFaces('only_one_face'),
  moveCloser('move_closer'),
  moveAway('move_away'),
  centerFace('center_face'),
  lookStraight('look_straight'),
  openEyes('open_eyes'),
  perfect('face_detected_wait');

  final String messageKey;
  const FaceInstruction(this.messageKey);

  // Get translated message
  String getMessage(Map<String, String>? translations) {
    final fallbacks = {
      'detecting_face': 'Detecting face...',
      'face_not_detected': 'Face not detected',
      'only_one_face': 'Only one face allowed',
      'move_closer': 'Move closer',
      'move_away': 'Move away',
      'center_face': 'Center your face',
      'look_straight': 'Look straight',
      'open_eyes': 'Open your eyes',
      'face_detected_wait': 'Face Detected, Please Wait...',
    };

    if (translations != null && translations.containsKey(messageKey)) {
      final value = translations[messageKey]!;
      if (value.isNotEmpty) return value;
    }
    return fallbacks[messageKey] ?? messageKey;
  }
}

class SelfieProvider extends ChangeNotifier {
  CameraController? cameraController;
  final FaceDetectorService _faceDetectorService = FaceDetectorService();

  bool isInitialized = false;
  FaceInstruction currentInstruction = FaceInstruction.detecting;
  bool isPerfectMatch = false;
  bool showCaptureButton = false;

  String? capturedImagePath;
  CameraLensDirection direction = CameraLensDirection.front;
  CameraDescription? _currentCamera;

  FaceInstruction? _lastInstruction;
  bool _isProcessingFrame = false;
  int _frameCount = 0;

  // Translation support
  Map<String, String>? _translations;
  String _currentLanguage = 'en';
  bool _translationsLoaded = false;

  SelfieProvider() {
    _loadTranslations();
  }

  Future<void> _loadTranslations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentLanguage = prefs.getString(PrefKeys.selectedLanguage) ?? 'en';

      final savedTranslations = prefs.getString(PrefKeys.translations);
      if (savedTranslations != null && savedTranslations.isNotEmpty) {
        try {
          final decoded = json.decode(savedTranslations);
          if (decoded is Map<String, dynamic>) {
            _translations = Map<String, String>.from(decoded);
            _translationsLoaded = true;
            print('✅ SelfieProvider: Loaded translations');
            return;
          }
        } catch (e) {
          print('❌ SelfieProvider: Error parsing translations: $e');
        }
      }

      // Use fallback translations
      _translations = _getFallbackTranslations(_currentLanguage);
      _translationsLoaded = true;
    } catch (e) {
      print('❌ SelfieProvider: Error loading translations: $e');
      _translations = _getFallbackTranslations('en');
      _translationsLoaded = true;
    }
  }

  Map<String, String> _getFallbackTranslations(String lang) {
    final fallbacks = {
      'en': {
        'detecting_face': 'Detecting face...',
        'face_not_detected': 'Face not detected',
        'only_one_face': 'Only one face allowed',
        'move_closer': 'Move closer',
        'move_away': 'Move away',
        'center_face': 'Center your face',
        'look_straight': 'Look straight',
        'open_eyes': 'Open your eyes',
        'face_detected_wait': 'Face Detected, Please Wait...',
      },
      'hi': {
        'detecting_face': 'चेहरा खोजा जा रहा है...',
        'face_not_detected': 'चेहरा नहीं मिला',
        'only_one_face': 'केवल एक चेहरा अनुमत है',
        'move_closer': 'पास आएं',
        'move_away': 'दूर हटें',
        'center_face': 'चेहरा केंद्र में रखें',
        'look_straight': 'सीधे देखें',
        'open_eyes': 'आँखें खोलें',
        'face_detected_wait': 'चेहरा मिला, कृपया प्रतीक्षा करें...',
      },
      'te': {
        'detecting_face': 'ముఖాన్ని గుర్తిస్తోంది...',
        'face_not_detected': 'ముఖం కనుగొనబడలేదు',
        'only_one_face': 'ఒక ముఖం మాత్రమే అనుమతించబడుతుంది',
        'move_closer': 'దగ్గరకు రండి',
        'move_away': 'దూరంగా వెళ్ళండి',
        'center_face': 'ముఖాన్ని మధ్యలో ఉంచండి',
        'look_straight': 'నేరుగా చూడండి',
        'open_eyes': 'కళ్ళు తెరవండి',
        'face_detected_wait': 'ముఖం కనుగొనబడింది, దయచేసి వేచి ఉండండి...',
      },
      'kn': {
        'detecting_face': 'ಮುಖ ಪತ್ತೆ ಮಾಡುತ್ತಿದೆ...',
        'face_not_detected': 'ಮುಖ ಪತ್ತೆಯಾಗಿಲ್ಲ',
        'only_one_face': 'ಒಂದು ಮುಖ ಮಾತ್ರ ಅನುಮತಿಸಲಾಗಿದೆ',
        'move_closer': 'ಹತ್ತಿರ ಬನ್ನಿ',
        'move_away': 'ದೂರ ಸರಿಯಿರಿ',
        'center_face': 'ಮುಖವನ್ನು ಮಧ್ಯದಲ್ಲಿ ಇರಿಸಿ',
        'look_straight': 'ನೇರವಾಗಿ ನೋಡಿ',
        'open_eyes': 'ಕಣ್ಣುಗಳನ್ನು ತೆರೆಯಿರಿ',
        'face_detected_wait': 'ಮುಖ ಪತ್ತೆಯಾಯಿತು, ದಯವಿಟ್ಟು ನಿರೀಕ್ಷಿಸಿ...',
      },
      'ta': {
        'detecting_face': 'முகத்தை கண்டறிகிறது...',
        'face_not_detected': 'முகம் கண்டறியப்படவில்லை',
        'only_one_face': 'ஒரு முகம் மட்டுமே அனுமதிக்கப்படுகிறது',
        'move_closer': 'நெருங்கி வாருங்கள்',
        'move_away': 'விலகிச் செல்லுங்கள்',
        'center_face': 'முகத்தை மையத்தில் வைக்கவும்',
        'look_straight': 'நேராக பாருங்கள்',
        'open_eyes': 'கண்களைத் திறக்கவும்',
        'face_detected_wait': 'முகம் கண்டறியப்பட்டது, தயவுசெய்து காத்திருக்கவும்...',
      },
      'mr': {
        'detecting_face': 'चेहरा शोधत आहे...',
        'face_not_detected': 'चेहरा आढळला नाही',
        'only_one_face': 'फक्त एक चेहरा अनुमत आहे',
        'move_closer': 'जवळ या',
        'move_away': 'दूर जा',
        'center_face': 'चेहरा मध्यभागी ठेवा',
        'look_straight': 'सरळ पहा',
        'open_eyes': 'डोळे उघडा',
        'face_detected_wait': 'चेहरा आढळला, कृपया प्रतीक्षा करा...',
      },
      'bn': {
        'detecting_face': 'মুখ শনাক্ত করা হচ্ছে...',
        'face_not_detected': 'মুখ পাওয়া যায়নি',
        'only_one_face': 'শুধুমাত্র একটি মুখ অনুমোদিত',
        'move_closer': 'কাছে আসুন',
        'move_away': 'দূরে সরুন',
        'center_face': 'মুখটি মাঝখানে রাখুন',
        'look_straight': 'সোজা তাকান',
        'open_eyes': 'চোখ খুলুন',
        'face_detected_wait': 'মুখ শনাক্ত হয়েছে, দয়া করে অপেক্ষা করুন...',
      },
      'ml': {
        'detecting_face': 'മുഖം കണ്ടെത്തുന്നു...',
        'face_not_detected': 'മുഖം കണ്ടെത്തിയില്ല',
        'only_one_face': 'ഒരു മുഖം മാത്രം അനുവദനീയമാണ്',
        'move_closer': 'അടുത്ത് വരിക',
        'move_away': 'ദൂരെ പോകുക',
        'center_face': 'മുഖം മധ്യത്തിൽ വയ്ക്കുക',
        'look_straight': 'നേരെ നോക്കുക',
        'open_eyes': 'കണ്ണുകൾ തുറക്കുക',
        'face_detected_wait': 'മുഖം കണ്ടെത്തി, ദയവായി കാത്തിരിക്കുക...',
      },
    };
    return fallbacks[lang] ?? fallbacks['en']!;
  }

  // Get translated instruction message
  String getInstructionMessage(FaceInstruction instruction) {
    if (!_translationsLoaded) {
      // Return default message if translations not loaded
      final fallbacks = {
        FaceInstruction.detecting: 'Detecting face...',
        FaceInstruction.noFace: 'Face not detected',
        FaceInstruction.multipleFaces: 'Only one face allowed',
        FaceInstruction.moveCloser: 'Move closer',
        FaceInstruction.moveAway: 'Move away',
        FaceInstruction.centerFace: 'Center your face',
        FaceInstruction.lookStraight: 'Look straight',
        FaceInstruction.openEyes: 'Open your eyes',
        FaceInstruction.perfect: 'Face Detected, Please Wait...',
      };
      return fallbacks[instruction] ?? instruction.messageKey;
    }
    return instruction.getMessage(_translations);
  }

  // Get current instruction message
  String get currentInstructionMessage {
    return getInstructionMessage(currentInstruction);
  }

  Future<void> initCamera() async {
    try {
      final cameras = await availableCameras();
      CameraDescription? targetCamera;

      for (var camera in cameras) {
        if (camera.lensDirection == direction) {
          targetCamera = camera;
          break;
        }
      }
      targetCamera ??= cameras.first;
      _currentCamera = targetCamera;

      cameraController = CameraController(
        targetCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      await cameraController!.initialize();
      isInitialized = true;
      _frameCount = 0;
      notifyListeners();

      _startFaceDetection();
    } catch (e) {
      debugPrint("Camera initialization error: $e");
    }
  }

  void _startFaceDetection() {
    if (cameraController == null) return;

    cameraController!.startImageStream((CameraImage image) async {
      _frameCount++;
      if (_frameCount % 2 != 0) return;
      if (_isProcessingFrame) return;
      _isProcessingFrame = true;

      try {
        final inputImage = _inputImageFromCameraImage(image);
        if (inputImage == null) return;

        final imageSize = Size(image.width.toDouble(), image.height.toDouble());
        final instruction = await _faceDetectorService.processImage(inputImage, imageSize);

        if (_lastInstruction != instruction) {
          _lastInstruction = instruction;

          currentInstruction = instruction;
          isPerfectMatch = (instruction == FaceInstruction.perfect);

          if (isPerfectMatch && !showCaptureButton) {
            Future.delayed(const Duration(seconds: 1), () {
              if (isPerfectMatch && !showCaptureButton) {
                showCaptureButton = true;
                notifyListeners();
              }
            });
          } else if (!isPerfectMatch && showCaptureButton) {
            showCaptureButton = false;
          }

          notifyListeners();
        }
      } catch (e) {
        debugPrint("Face detection error: $e");
      } finally {
        _isProcessingFrame = false;
      }
    });
  }

  InputImageRotation _getInputImageRotation(int sensorOrientation) {
    switch (sensorOrientation) {
      case 0:
        return InputImageRotation.rotation0deg;
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        return InputImageRotation.rotation0deg;
    }
  }

  InputImage? _inputImageFromCameraImage(CameraImage image) {
    if (cameraController == null || _currentCamera == null) return null;

    final sensorOrientation = _currentCamera!.sensorOrientation;
    final rotation = _getInputImageRotation(sensorOrientation);

    final format = Platform.isAndroid
        ? InputImageFormat.nv21
        : InputImageFormat.bgra8888;

    if (image.planes.length != 1) return null;
    final plane = image.planes.first;

    if (plane.bytes.isEmpty) return null;
    if (plane.bytesPerRow <= 0) return null;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> switchCamera() async {
    try {
      direction = direction == CameraLensDirection.front
          ? CameraLensDirection.back
          : CameraLensDirection.front;

      isInitialized = false;
      _lastInstruction = null;
      _isProcessingFrame = false;
      _frameCount = 0;
      showCaptureButton = false;
      notifyListeners();

      await cameraController?.stopImageStream();
      await cameraController?.dispose();
      cameraController = null;

      await initCamera();
    } catch (e) {
      debugPrint("Switch camera error: $e");
    }
  }

  Future<void> captureSelfie() async {
    if (cameraController == null || !cameraController!.value.isInitialized) {
      return;
    }
    try {
      await cameraController!.stopImageStream();
      final file = await cameraController!.takePicture();
      capturedImagePath = file.path;
      notifyListeners();
    } catch (e) {
      debugPrint("Capture error: $e");
    }
  }

  void retakeSelfie() {
    capturedImagePath = null;
    currentInstruction = FaceInstruction.detecting;
    isPerfectMatch = false;
    showCaptureButton = false;
    _lastInstruction = null;
    _isProcessingFrame = false;
    _frameCount = 0;
    notifyListeners();
    initCamera();
  }

  @override
  void dispose() {
    cameraController?.stopImageStream();
    cameraController?.dispose();
    _faceDetectorService.dispose();
    super.dispose();
  }
}