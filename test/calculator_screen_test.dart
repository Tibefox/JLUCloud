import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jlu_cloud/data/app_controller.dart';
import 'package:jlu_cloud/data/data_source.dart';
import 'package:jlu_cloud/screens/calculator_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('goal results follow the selected metric and current inputs', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppController(DemoDataSource());
    addTearDown(controller.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(500, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CalculatorScreen(controller: controller)),
      ),
    );
    await tester.tap(find.text('目标反推'));
    await tester.pumpAndSettle();

    final calculate = find.widgetWithText(FilledButton, '计算');
    await tester.tap(calculate);
    await tester.pumpAndSettle();
    final result = find.widgetWithText(Card, '结论');
    expect(
      find.descendant(of: result, matching: find.text('85')),
      findsOneWidget,
    );

    await tester.tap(find.text('按绩点'));
    await tester.pumpAndSettle();
    expect(find.text('结论'), findsNothing);

    await tester.tap(calculate);
    await tester.pumpAndSettle();
    expect(find.text('3.30'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, '目标总绩点'), '3.5');
    await tester.pumpAndSettle();
    expect(find.text('结论'), findsNothing);
    await tester.tap(calculate);
    await tester.pumpAndSettle();
    expect(find.text('3.50'), findsOneWidget);
  });
}
