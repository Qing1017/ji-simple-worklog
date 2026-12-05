import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ji_simple_worklog/core/text_display.dart';
import 'package:ji_simple_worklog/core/text_input.dart';
import 'package:ji_simple_worklog/widgets/name_text.dart';

void main() {
  testWidgets('补扣名称输入框可以输入中间空格', (WidgetTester tester) async {
    final TextEditingController controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(
            controller: controller,
            maxLength: 50,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.next,
            maxLines: 1,
            minLines: 1,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '月度 饭补');
    await tester.pump();
    expect(controller.text, '月度 饭补');
    expect(controller.text.contains(' '), isTrue);
  });

  test('其他文本框用的 plainTextFormatters 只挡换行，不挡空格', () {
    const TextEditingValue oldValue = TextEditingValue(text: '月度');
    const TextEditingValue newValue = TextEditingValue(text: '月度 饭补');
    TextEditingValue result = newValue;
    for (final TextInputFormatter formatter in plainTextFormatters) {
      result = formatter.formatEditUpdate(oldValue, result);
    }
    expect(result.text, '月度 饭补');
  });

  test('纯空格名称展示兜底为 [空格]，有内容的名称原样保留', () {
    expect(displayName('   '), '[空格]');
    expect(displayName(''), '[空格]');
    expect(displayName(' 月度 饭补 '), ' 月度 饭补 ');
    expect(isBlankName('\u3000\u3000'), isTrue);
  });

  testWidgets('NameText 对纯空格渲染 [空格] 占位块', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: NameText('   '))),
    );
    expect(find.text('[空格]'), findsOneWidget);
  });
}