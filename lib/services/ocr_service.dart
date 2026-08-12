import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;

import '../models/pan_card_data.dart';
import '../helpers/pan_extractor.dart';

/// Service for performing OCR on images using Google ML Kit
class OcrService {
  final TextRecognizer _textRecognizer = TextRecognizer();

  /// Process image and extract PAN card data
  Future<PanCardData> extractPanDataFromImage(File imageFile) async {
    try {
      // Process the image with ML Kit
      final inputImage = InputImage.fromFile(imageFile);
      final RecognizedText recognizedText = await _textRecognizer.processImage(inputImage);

      // Extract all text
      String fullText = recognizedText.text;

      // Log the extracted text for debugging
      print('OCR Extracted Text: $fullText');

      // Extract PAN card data from the text
      return PanExtractor.extractPanData(fullText);
    } catch (e) {
      print('OCR Error: $e');
      return PanCardData.empty();
    }
  }

  /// Process image bytes and extract PAN card data
  Future<PanCardData> extractPanDataFromBytes(Uint8List imageBytes) async {
    try {
      final inputImage = InputImage.fromBytes(
        bytes: imageBytes,
        metadata: InputImageMetadata(
          size: const Size(1920, 1080),
          format: InputImageFormat.nv21,
          rotation: InputImageRotation.rotation0deg,
          bytesPerRow: 1920,
        ),
      );

      final RecognizedText recognizedText = await _textRecognizer.processImage(inputImage);
      String fullText = recognizedText.text;

      print('OCR Extracted Text: $fullText');

      return PanExtractor.extractPanData(fullText);
    } catch (e) {
      print('OCR Error: $e');
      return PanCardData.empty();
    }
  }

  /// Process image file with quality checks
  Future<({PanCardData data, bool isValid})> processPanCardImage(File imageFile) async {
    // First, extract text
    final panData = await extractPanDataFromImage(imageFile);

    // Check if the extracted data is valid
    final isValid = panData.isValid;

    return (data: panData, isValid: isValid);
  }

  /// Dispose of the text recognizer
  void dispose() {
    _textRecognizer.close();
  }
}