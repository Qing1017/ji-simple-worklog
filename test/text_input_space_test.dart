import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ji_simple_worklog/core/text_input.dart';

void main() {
  testWidgets('名称类输入框允许中文与数字之间的空格', (WidgetTester tester) async {
    final TextEditingController controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(
            controller: controller,
            inputFormatters: plainTextFormatters,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '正班 8小时');
    expect(controller.text, '正班 8小时');

    await tester.enterText(find.byType(TextField), '月度 饭补');
    expect(controller.text, '月度 饭补');
  });

  testWidgets('名称类输入框只挡换行，不挡空格', (WidgetTester tester) async {
    final TextEditingController controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(
            controller: controller,
            inputFormatters: plainTextFormatters,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '白班 夜班 2倍');
    expect(controller.text, '白班 夜班 2倍');
    expect(controller.text.contains('\n'), isFalse);
  });

  test('cleanUserText 只去掉首尾空白，中间空格保留', () {
    expect(cleanUserText('  正班 8小时  '), '正班 8小时');
    expect(cleanUserText('月度 饭补'), '月度 饭补');
    expect(cleanUserText('   '), '');
  });
}