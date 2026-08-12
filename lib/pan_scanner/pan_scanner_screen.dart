import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../models/pan_card_data.dart';
import '../../services/ocr_service.dart';
import '../../services/image_processing_service.dart';
import '../services/permission_service.dart';
import '../store_selection_screen.dart';
import 'pan_preview_screen.dart';
import 'pan_loading_screen.dart';
import 'pan_error_screen.dart';

class PanScannerScreen extends StatefulWidget {
  final Function(PanCardData)? onSuccess;
  final VoidCallback? onCancel;

  const PanScannerScreen({
    super.key,
    this.onSuccess,
    this.onCancel,
  });

  @override
  State<PanScannerScreen> createState() => _PanScannerScreenState();
}

class _PanScannerScreenState extends State<PanScannerScreen> with WidgetsBindingObserver {
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  bool _isCameraInitialized = false;
  bool _isCameraReady = false;
  bool _isInitializing = false;
  bool _isPermissionDeniedPermanently = false;
  bool _flashEnabled = false;
  bool _hasPermission = false;
  bool _isPermissionChecked = false;
  bool _isCapturing = false;
  bool _isQualityChecking = false;

  final OcrService _ocrService = OcrService();

  // Translation variables
  Map<String, String>? _translations;
  String _currentLanguage = 'en';
  bool _translationsLoaded = false;

  // API Configuration
  static const String API_BASE_URL = 'https://your-domain.com';
  static const String UPLOAD_PATH = '/storage/app/public/delivery_boy_documents/';

  // Fallback translations for ALL 8 languages
  final Map<String, Map<String, String>> _fallbackTranslations = {
    'en': {
      'scan_pan': 'Scan PAN Card',
      'place_pan_instruction': 'Place PAN on a flat surface. Hold camera still and capture picture',
      'back': 'Back',
      'capture': 'Capture',
    },
    'hi': {
      'scan_pan': 'पैन कार्ड स्कैन करें',
      'place_pan_instruction': 'पैन को सपाट सतह पर रखें। कैमरा स्थिर रखें और तस्वीर लें',
      'back': 'वापस',
      'capture': 'कैप्चर करें',
    },
    'te': {
      'scan_pan': 'పాన్ కార్డ్ స్కాన్ చేయండి',
      'place_pan_instruction': 'పాన్ ను ఫ్లాట్ ఉపరితలంపై ఉంచండి. కెమెరాను స్థిరంగా ఉంచి ఫోటో తీయండి',
      'back': 'వెనుకకు',
      'capture': 'క్యాప్చర్ చేయండి',
    },
    'kn': {
      'scan_pan': 'PAN ಕಾರ್ಡ್ ಸ್ಕ್ಯಾನ್ ಮಾಡಿ',
      'place_pan_instruction': 'PAN ಅನ್ನು ಸಮತಟ್ಟಾದ ಮೇಲ್ಮೈಯಲ್ಲಿ ಇರಿಸಿ. ಕ್ಯಾಮೆರಾವನ್ನು ಸ್ಥಿರವಾಗಿ ಹಿಡಿದು ಚಿತ್ರ ತೆಗೆಯಿರಿ',
      'back': 'ಹಿಂದೆ',
      'capture': 'ಸೆರೆಹಿಡಿಯಿರಿ',
    },
    'ta': {
      'scan_pan': 'PAN அட்டையை ஸ்கேன் செய்யவும்',
      'place_pan_instruction': 'PAN ஐ தட்டையான மேற்பரப்பில் வைக்கவும். கேமராவை நிலையாக வைத்து படம் எடுக்கவும்',
      'back': 'பின்',
      'capture': 'பிடிக்கவும்',
    },
    'mr': {
      'scan_pan': 'PAN कार्ड स्कॅन करा',
      'place_pan_instruction': 'PAN सपाट पृष्ठभागावर ठेवा. कॅमेरा स्थिर ठेवा आणि फोटो काढा',
      'back': 'मागे',
      'capture': 'कॅप्चर करा',
    },
    'bn': {
      'scan_pan': 'PAN কার্ড স্ক্যান করুন',
      'place_pan_instruction': 'PAN একটি সমতল পৃষ্ঠে রাখুন। ক্যামেরা স্থির রাখুন এবং ছবি তুলুন',
      'back': 'পেছনে',
      'capture': 'ক্যাপচার করুন',
    },
    'ml': {
      'scan_pan': 'PAN കാർഡ് സ്കാൻ ചെയ്യുക',
      'place_pan_instruction': 'PAN ഒരു പരന്ന പ്രതലത്തിൽ വയ്ക്കുക. ക്യാമറ സ്ഥിരമായി പിടിച്ച് ചിത്രമെടുക്കുക',
      'back': 'തിരികെ',
      'capture': 'പകർത്തുക',
    },
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadTranslations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPermissionsAndInitialize();
    });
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
            final keys = ['scan_pan', 'place_pan_instruction', 'back', 'capture'];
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
              print('✅ PanScanner: Loaded translations from SharedPreferences');
              return;
            }
          }
        } catch (e) {
          print('❌ PanScanner: Parse error: $e');
        }
      }

      // Use fallback translations
      if (_fallbackTranslations.containsKey(_currentLanguage)) {
        setState(() {
          _translations = _fallbackTranslations[_currentLanguage];
          _translationsLoaded = true;
        });
        print('✅ PanScanner: Using fallback translations for $_currentLanguage');
      } else {
        setState(() {
          _translations = _fallbackTranslations['en'];
          _translationsLoaded = true;
        });
        print('✅ PanScanner: Using English fallback translations');
      }
    } catch (e) {
      print('❌ PanScanner: Error loading translations: $e');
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
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _ocrService.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _cameraController?.dispose();
      _isCameraReady = false;
      _isCameraInitialized = false;
    } else if (state == AppLifecycleState.resumed) {
      if (!_hasPermission && !_isPermissionDeniedPermanently) {
        _checkPermissionsAndInitialize();
      } else if (_hasPermission && !_isCameraInitialized && !_isInitializing) {
        _initializeCamera();
      }
    }
  }

  Future<void> _checkPermissionsAndInitialize() async {
    if (_isInitializing) return;
    setState(() => _isInitializing = true);

    try {
      final status = await PermissionService.getCameraPermission();
      if (status.isGranted) {
        setState(() {
          _hasPermission = true;
          _isPermissionChecked = true;
          _isPermissionDeniedPermanently = false;
          _isInitializing = false;
        });
        await _initializeCamera();
      } else if (status.isPermanentlyDenied) {
        setState(() {
          _hasPermission = false;
          _isPermissionChecked = true;
          _isPermissionDeniedPermanently = true;
          _isInitializing = false;
        });
      } else {
        setState(() {
          _hasPermission = false;
          _isPermissionChecked = true;
          _isInitializing = false;
        });
      }
    } catch (e) {
      setState(() => _isInitializing = false);
    }
  }

  Future<void> _initializeCamera() async {
    if (_isInitializing) return;
    setState(() => _isInitializing = true);

    try {
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) return;

      final camera = _cameras!.firstWhere(
            (cam) => cam.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras!.first,
      );

      _cameraController = CameraController(
        camera,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await _cameraController!.initialize();

      setState(() {
        _isCameraInitialized = true;
        _isCameraReady = true;
        _isInitializing = false;
      });
    } catch (e) {
      setState(() {
        _isInitializing = false;
        _isCameraInitialized = false;
        _isCameraReady = false;
      });
    }
  }

  Future<void> _captureImage() async {
    if (_isCapturing || _cameraController == null || !_cameraController!.value.isInitialized) return;

    setState(() => _isCapturing = true);

    try {
      final XFile imageFile = await _cameraController!.takePicture();
      await _processCapturedImage(File(imageFile.path));
    } catch (e) {
      setState(() => _isCapturing = false);
    }
  }

  Future<void> _processCapturedImage(File imageFile) async {
    try {
      setState(() => _isQualityChecking = true);

      final qualityResult = await ImageProcessingService.checkImageQuality(imageFile);
      final croppedImage = await ImageProcessingService.cropPanCard(imageFile);
      final compressedImage = await ImageProcessingService.compressImage(croppedImage);

      final panData = await _showLoadingAndProcess(compressedImage);

      if (panData != null && panData.isValid) {
        final savedImagePath = await _saveImageToStorage(compressedImage);
        _navigateToPreview(panData, File(savedImagePath));
      } else {
        _showErrorScreen(imageFile: compressedImage, panData: panData);
      }
    } catch (e) {
      setState(() {
        _isQualityChecking = false;
        _isCapturing = false;
      });
    }
  }

  Future<String> _saveImageToStorage(File imageFile) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final fileName = 'pan_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final savedPath = '${appDir.path}/$fileName';
      final savedFile = await imageFile.copy(savedPath);
      return savedFile.path;
    } catch (e) {
      return imageFile.path;
    }
  }

  Future<PanCardData?> _showLoadingAndProcess(File imageFile) async {
    final completer = Completer<PanCardData?>();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PanLoadingScreen(
          onComplete: () async {
            try {
              final panData = await _ocrService.extractPanDataFromImage(imageFile);
              if (!completer.isCompleted) {
                completer.complete(panData);
              }
            } catch (e) {
              if (!completer.isCompleted) {
                completer.complete(null);
              }
            }
          },
          onCancel: () {
            if (!completer.isCompleted) {
              completer.complete(null);
            }
          },
        ),
      ),
    );

    return completer.future;
  }

  void _showErrorScreen({required File imageFile, PanCardData? panData}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PanErrorScreen(
          imageFile: imageFile,
          panData: panData,
          onRetake: () {
            setState(() {
              _isCapturing = false;
              _isQualityChecking = false;
            });
          },
          onContinue: (data) {
            if (data != null) {
              _navigateToPreview(data, imageFile);
            }
          },
        ),
      ),
    );
  }

  void _navigateToPreview(PanCardData panData, File imageFile) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PanPreviewScreen(
          panData: panData,
          imageFile: imageFile,
          onSubmit: (data) async {
            await _uploadPanData(data, imageFile);
            widget.onSuccess?.call(data);
            Navigator.popUntil(context, (route) => route.isFirst);
          },
          onRetake: () {
            setState(() {
              _isCapturing = false;
              _isQualityChecking = false;
            });
          },
        ),
      ),
    );
  }

  Future<void> _uploadPanData(PanCardData panData, File imageFile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storeData = json.decode(prefs.getString('reg_storeData') ?? '{}');
      final deliveryBoyId = prefs.getInt('delivery_boy_id') ?? 1;

      final imageUrl = await _uploadImage(imageFile, deliveryBoyId);
      await _updateDeliveryBoyWithPanData(deliveryBoyId, panData, imageUrl);

    } catch (e) {
      print('Error uploading PAN data: $e');
    }
  }

  Future<String> _uploadImage(File imageFile, int deliveryBoyId) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$API_BASE_URL/upload_pan_image.php'),
      );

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
    } catch (e) {
      print('Upload error: $e');
      return '';
    }
  }

  Future<void> _updateDeliveryBoyWithPanData(
      int deliveryBoyId,
      PanCardData panData,
      String imageUrl,
      ) async {
    try {
      final response = await http.put(
        Uri.parse('$API_BASE_URL/api.php?table=delivery_boys'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'id': deliveryBoyId,
          'pan_number': panData.panNumber,
          'pan_name': panData.fullName,
          'pan_dob': panData.dob,
          'pan_father_name': panData.fatherName,
          'pan_gender': panData.gender,
          'pan_image_path': imageUrl,
          'pan_verified': 1,
        }),
      );

      final responseData = json.decode(response.body);
      print('Update response: $responseData');

    } catch (e) {
      print('Error updating delivery boy: $e');
    }
  }

  void _toggleFlash() async {
    if (_cameraController == null) return;
    try {
      final newState = !_flashEnabled;
      await _cameraController!.setFlashMode(newState ? FlashMode.torch : FlashMode.off);
      setState(() => _flashEnabled = newState);
    } catch (e) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_translationsLoaded) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    if (!_isCameraInitialized || _cameraController == null || !_cameraController!.value.isInitialized) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    // Get translated texts
    final scanPan = _translate('scan_pan', 'Scan PAN Card');
    final placePanInstruction = _translate('place_pan_instruction', 'Place PAN on a flat surface. Hold camera still and capture picture');
    final back = _translate('back', 'Back');
    final capture = _translate('capture', 'Capture');

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          scanPan,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () async {
            widget.onCancel?.call();
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('reg_screen', 'aadhaar');

            if (!context.mounted) return;
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Map<String, dynamic> storeData = {};
              try { storeData = json.decode(prefs.getString('reg_storeData') ?? '{}'); } catch (_) {}
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => SubmitAadhaarScreen(storeData: storeData)),
              );
            }
          },
        ),
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(_cameraController!),
          _buildOverlay(),
          _buildInstructions(placePanInstruction),
          _buildBottomControls(capture),
        ],
      ),
    );
  }

  Widget _buildOverlay() {
    return CustomPaint(
      painter: _PanFramePainter(),
      child: Container(width: double.infinity, height: double.infinity),
    );
  }

  Widget _buildInstructions(String instructionText) {
    return Positioned(
      top: 120,
      left: 24,
      right: 24,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFCA28),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          instructionText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.black,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls(String captureText) {
    return Positioned(
      bottom: 40,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            icon: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 28),
            onPressed: () {},
          ),
          GestureDetector(
            onTap: _isCapturing ? null : _captureImage,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: Padding(
                padding: const EdgeInsets.all(4.0),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isCapturing ? Colors.grey : Colors.white,
                  ),
                  child: _isQualityChecking || _isCapturing
                      ? const Center(
                    child: CircularProgressIndicator(color: Colors.black),
                  )
                      : Center(
                    child: Text(
                      captureText,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.image_outlined, color: Colors.white, size: 32),
            onPressed: () {},
          ),
        ],
      ),
    );
  }
}

class _PanFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final frameWidth = size.width * 0.85;
    final frameHeight = frameWidth / 1.58;
    final frameX = (size.width - frameWidth) / 2;
    final frameY = (size.height - frameHeight) / 2;

    final frameRect = Rect.fromLTWH(frameX, frameY, frameWidth, frameHeight);
    final rrect = RRect.fromRectAndRadius(frameRect, const Radius.circular(16));

    final fullPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final framePath = Path()..addRRect(rrect);
    final outsidePath = Path.combine(PathOperation.difference, fullPath, framePath);
    canvas.drawPath(outsidePath, Paint()..color = Colors.black54..style = PaintingStyle.fill);

    canvas.drawRRect(rrect, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2);

    final cornerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    const cornerLength = 30.0;
    const offset = 4.0;

    canvas.drawLine(Offset(frameX - offset, frameY + cornerLength), Offset(frameX - offset, frameY - offset), cornerPaint);
    canvas.drawLine(Offset(frameX - offset, frameY - offset), Offset(frameX + cornerLength, frameY - offset), cornerPaint);
    canvas.drawLine(Offset(frameX + frameWidth - cornerLength, frameY - offset), Offset(frameX + frameWidth + offset, frameY - offset), cornerPaint);
    canvas.drawLine(Offset(frameX + frameWidth + offset, frameY - offset), Offset(frameX + frameWidth + offset, frameY + cornerLength), cornerPaint);
    canvas.drawLine(Offset(frameX - offset, frameY + frameHeight - cornerLength), Offset(frameX - offset, frameY + frameHeight + offset), cornerPaint);
    canvas.drawLine(Offset(frameX - offset, frameY + frameHeight + offset), Offset(frameX + cornerLength, frameY + frameHeight + offset), cornerPaint);
    canvas.drawLine(Offset(frameX + frameWidth - cornerLength, frameY + frameHeight + offset), Offset(frameX + frameWidth + offset, frameY + frameHeight + offset), cornerPaint);
    canvas.drawLine(Offset(frameX + frameWidth + offset, frameY + frameHeight - cornerLength), Offset(frameX + frameWidth + offset, frameY + frameHeight + offset), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}