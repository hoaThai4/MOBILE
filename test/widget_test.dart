// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mini_shop_manager/main.dart';

void main() {
  testWidgets('App starts and shows title', (WidgetTester tester) async {
    // Build the app and verify the main title is present.
    await tester.pumpWidget(const MiniShopApp());
    await tester.pumpAndSettle();

    expect(find.text('Mini Shop Manager'), findsOneWidget);
  });
}
