import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:tryeatdelivery/selfie/services/selfie_provider.dart';

class FaceDetectorService {
  late final FaceDetector _faceDetector;
  bool _isProcessing = false;

  FaceDetectorService() {
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        enableContours: false,
        enableClassification: true,
        performanceMode: FaceDetectorMode.fast, // change to .accurate for testing
        enableTracking: false,
        minFaceSize: 0.1,
      ),
    );
  }

  Future<FaceInstruction> processImage(InputImage inputImage, Size imageSize) async {
    if (_isProcessing) return FaceInstruction.detecting;
    _isProcessing = true;

    try {
      final faces = await _faceDetector.processImage(inputImage);
      // Optional debug log:
      // debugPrint('Faces detected: ${faces.length}');

      if (faces.isEmpty) {
        return FaceInstruction.noFace;
      }

      if (faces.length > 1) {
        return FaceInstruction.multipleFaces;
      }

      final Face face = faces.first;

      // Check face size
      final Rect faceRect = face.boundingBox;
      final double faceArea = faceRect.width * faceRect.height;
      final double imageArea = imageSize.width * imageSize.height;
      final double faceRatio = faceArea / imageArea;

      if (faceRatio < 0.10) {
        return FaceInstruction.moveCloser;
      }
      if (faceRatio > 0.50) {
        return FaceInstruction.moveAway;
      }

      // Check centering
      final double faceCenterX = faceRect.center.dx;
      final double imageCenterX = imageSize.width / 2;
      final double horizontalOffset = (faceCenterX - imageCenterX).abs();
      final double maxOffset = imageSize.width * 0.30;

      if (horizontalOffset > maxOffset) {
        return FaceInstruction.centerFace;
      }

      // Check head position (if available)
      final double? headY = face.headEulerAngleY;
      final double? headZ = face.headEulerAngleZ;

      if (headY != null && (headY > 30 || headY < -30)) {
        return FaceInstruction.lookStraight;
      }

      if (headZ != null && (headZ > 30 || headZ < -30)) {
        return FaceInstruction.lookStraight;
      }

      // Check eyes open (if available)
      final double? leftEye = face.leftEyeOpenProbability;
      final double? rightEye = face.rightEyeOpenProbability;

      if (leftEye != null && rightEye != null) {
        if (leftEye < 0.3 || rightEye < 0.3) {
          return FaceInstruction.openEyes;
        }
      }

      return FaceInstruction.perfect;
    } catch (e) {
      debugPrint("Face detection error: $e");
      return FaceInstruction.detecting;
    } finally {
      _isProcessing = false;
    }
  }

  void dispose() {
    _faceDetector.close();
  }
}