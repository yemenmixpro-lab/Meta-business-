import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stylish/main.dart';

void main() {
  testWidgets('Home screen renders without Supabase configuration',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('تسوّق خدماتك'), findsOneWidget);
    expect(find.text('كل ما تحتاجه في مكان واحد'), findsOneWidget);
  });
}
