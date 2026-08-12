import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// Custom permission service that handles all permission operations
class PermissionService {
  /// Check and request camera permission
  static Future<PermissionStatus> getCameraPermission() async {
    if (Platform.isAndroid) {
      // For Android, we need to check and request properly
      final status = await Permission.camera.status;

      if (status.isDenied) {
        // Request permission if denied
        final result = await Permission.camera.request();
        return result;
      }

      if (status.isPermanentlyDenied) {
        // Permission permanently denied
        return status;
      }

      return status;
    } else if (Platform.isIOS) {
      // iOS permission handling
      final status = await Permission.camera.status;

      if (status.isDenied) {
        final result = await Permission.camera.request();
        return result;
      }

      return status;
    }

    return PermissionStatus.denied;
  }

  /// Check if camera permission is granted
  static Future<bool> isCameraPermissionGranted() async {
    final status = await Permission.camera.status;
    return status.isGranted;
  }

  /// Open app settings
  static Future<void> openSettings() async {
    await openAppSettings();
  }

  /// Show permission dialog with custom UI
  static Future<bool> showPermissionDialog(
      BuildContext context, {
        required String title,
        required String message,
        required String cancelText,
        required String confirmText,
        VoidCallback? onCancel,
        VoidCallback? onConfirm,
      }) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context, false);
              onCancel?.call();
            },
            child: Text(cancelText),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context, true);
              onConfirm?.call();
            },
            child: Text(confirmText),
          ),
        ],
      ),
    ) ?? false;
  }
}