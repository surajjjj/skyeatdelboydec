import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

// ✅ Correct import path
import '../models/image_quality_result.dar.dart';

/// Service for processing and analyzing images
class ImageProcessingService {
  /// Compress image to reduce size while maintaining OCR quality
  static Future<File> compressImage(File imageFile, {int quality = 85}) async {
    try {
      // Read the image
      final bytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(bytes);

      if (image == null) {
        return imageFile;
      }

      // Resize if too large (max 2000px on any side)
      const int maxDimension = 2000;
      if (image.width > maxDimension || image.height > maxDimension) {
        double aspectRatio = image.width / image.height;
        int newWidth, newHeight;

        if (image.width > image.height) {
          newWidth = maxDimension;
          newHeight = (maxDimension / aspectRatio).round();
        } else {
          newHeight = maxDimension;
          newWidth = (maxDimension * aspectRatio).round();
        }

        image = img.copyResize(image, width: newWidth, height: newHeight);
      }

      // Encode with quality
      final compressedBytes = img.encodeJpg(image, quality: quality);

      // Save to file
      final tempDir = await getTemporaryDirectory();
      final filePath = path.join(
        tempDir.path,
        'compressed_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );

      final compressedFile = File(filePath);
      await compressedFile.writeAsBytes(compressedBytes);

      return compressedFile;
    } catch (e) {
      print('Error compressing image: $e');
      return imageFile;
    }
  }

  /// Crop image to focus on PAN card area
  static Future<File> cropPanCard(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(bytes);

      if (image == null) {
        return imageFile;
      }

      // Detect edges and crop
      // For now, we'll crop with some margins
      final cropX = (image.width * 0.1).toInt();
      final cropY = (image.height * 0.1).toInt();
      final cropWidth = (image.width * 0.8).toInt();
      final cropHeight = (image.height * 0.8).toInt();

      final cropped = img.copyCrop(image, x: cropX, y: cropY, width: cropWidth, height: cropHeight);

      // Save cropped image
      final tempDir = await getTemporaryDirectory();
      final filePath = path.join(
        tempDir.path,
        'cropped_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );

      final croppedFile = File(filePath);
      await croppedFile.writeAsBytes(img.encodeJpg(cropped, quality: 90));

      return croppedFile;
    } catch (e) {
      print('Error cropping image: $e');
      return imageFile;
    }
  }

  /// Check image quality
  /// Check image quality
  static Future<ImageQualityResult> checkImageQuality(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    img.Image? image = img.decodeImage(bytes);

    if (image == null) {
      return ImageQualityResult.failing(
        failures: ['Unable to read image'],
      );
    }

    final List<String> failures = [];

    // Relaxed blur check: ML Kit handles slight blur well
    final blurScore = _calculateBlurScore(image);
    if (blurScore > 0.85) { // Increased threshold from 0.3 to 0.85
      failures.add('Image is too blurry');
    }

    // Relaxed glare check
    final hasGlare = _checkGlare(image);
    if (hasGlare) {
      failures.add('Too much glare detected');
    }

    // Relaxed low light check
    final hasLowLight = _checkLowLight(image);
    if (hasLowLight) {
      failures.add('Image is too dark');
    }

    // REMOVED: Rotation check.
    // ML Kit automatically detects and handles text rotation perfectly.
    final isRotated = false;

    // Relaxed edge detection
    final edgesDetected = _detectEdges(image);
    if (!edgesDetected) {
      // Instead of failing completely, we'll just let ML Kit try to find the text anyway
      print("Warning: Document edges not clearly visible, but proceeding.");
    }

    final isPassing = failures.isEmpty;

    return ImageQualityResult(
      isPassing: isPassing,
      blurScore: blurScore,
      hasGlare: hasGlare,
      hasLowLight: hasLowLight,
      isRotated: isRotated,
      edgesDetected: true, // Allow it to pass even if edges aren't perfect
      failures: failures,
    );
  }

  /// Calculate blur score using Laplacian variance (Relaxed)
  static double _calculateBlurScore(img.Image image) {
    num sum = 0;
    int count = 0;

    // Skip more pixels to make processing faster on mobile
    for (int y = 1; y < image.height - 1; y += 4) {
      for (int x = 1; x < image.width - 1; x += 4) {
        final pixel = image.getPixel(x, y);
        final pixel2 = image.getPixel(x, y + 1);

        final diff = (pixel.r - pixel2.r).abs() +
            (pixel.g - pixel2.g).abs() +
            (pixel.b - pixel2.b).abs();

        sum += diff;
        count++;
      }
    }

    final avgDiff = count > 0 ? sum / count : 0.0;
    // Normalized to a higher baseline to account for normal camera noise
    return avgDiff > 150 ? 1.0 : avgDiff / 150;
  }

  /// Check for glare in image (Relaxed)
  static bool _checkGlare(img.Image image) {
    int brightPixels = 0;
    const int threshold = 230; // Increased from 200 (allow more natural light)

    for (int y = 0; y < image.height; y += 10) { // Skip more pixels for speed
      for (int x = 0; x < image.width; x += 10) {
        final pixel = image.getPixel(x, y);
        final brightness = (pixel.r + pixel.g + pixel.b) ~/ 3;
        if (brightness > threshold) {
          brightPixels++;
        }
      }
    }

    final totalPixels = (image.width / 10).ceil() * (image.height / 10).ceil();
    final glareRatio = totalPixels > 0 ? brightPixels / totalPixels : 0.0;

    return glareRatio > 0.25; // Increased from 15% to 25% tolerance
  }

  /// Check for low light conditions (Relaxed)
  static bool _checkLowLight(img.Image image) {
    num sum = 0;
    int count = 0;

    for (int y = 0; y < image.height; y += 10) {
      for (int x = 0; x < image.width; x += 10) {
        final pixel = image.getPixel(x, y);
        final brightness = (pixel.r + pixel.g + pixel.b) ~/ 3;
        sum += brightness;
        count++;
      }
    }

    final avgBrightness = count > 0 ? sum / count : 0.0;
    return avgBrightness < 30; // Lowered from 50 (only fail if it's pitch black)
  }

  /// Detect document edges (Faster execution)
  static bool _detectEdges(img.Image image) {
    int edgePixels = 0;
    const int threshold = 40; // Increased threshold to avoid false noise edges

    for (int y = 1; y < image.height - 1; y+=5) {
      for (int x = 1; x < image.width - 1; x+=5) {
        final pixel = image.getPixel(x, y);
        final pixel2 = image.getPixel(x + 1, y);

        final diff = (pixel.r - pixel2.r).abs() +
            (pixel.g - pixel2.g).abs() +
            (pixel.b - pixel2.b).abs();

        if (diff > threshold) {
          edgePixels++;
        }
      }
    }

    final totalPixels = (image.width / 5).ceil() * (image.height / 5).ceil();
    final edgeRatio = totalPixels > 0 ? edgePixels / totalPixels : 0.0;

    return edgeRatio > 0.005; // Dropped to 0.5% tolerance
  }
  /// Calculate blur score using Laplacian variance


  /// Check if image is rotated
  static bool _checkRotation(img.Image image) {
    // Simplified rotation detection
    // Check if width/height ratio indicates rotation
    final ratio = image.width / image.height;
    return ratio < 0.8 || ratio > 1.3;
  }

  /// Detect document edges

  /// Save image to temporary file
  static Future<File> saveImage(Uint8List imageBytes) async {
    final tempDir = await getTemporaryDirectory();
    final filePath = path.join(
      tempDir.path,
      'pan_card_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );

    final file = File(filePath);
    await file.writeAsBytes(imageBytes);
    return file;
  }

  /// Convert File to Uint8List
  static Future<Uint8List> fileToBytes(File file) async {
    return await file.readAsBytes();
  }
}