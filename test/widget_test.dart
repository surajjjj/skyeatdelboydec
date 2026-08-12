// test/widget_test.dart
// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tryeatdelivery/main.dart';
import 'package:tryeatdelivery/modelightanddark/theme_manager.dart';

void main() {
  testWidgets('Delivery app loads', (WidgetTester tester) async {
    // Create a ThemeManager instance for testing
    final themeManager = ThemeManager();

    // Pump the widget with the required themeManager parameter
    await tester.pumpWidget(DeliveryApp(themeManager: themeManager));

    expect(find.byType(DeliveryApp), findsOneWidget);
  });
}