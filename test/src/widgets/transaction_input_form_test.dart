import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subcategory_household_accounts/src/data/data.dart';
import 'package:subcategory_household_accounts/src/widgets/transaction_input_form.dart';

void main() {
  // 支出収入入力画面の仮想のウィジェットを作成する
  Future<void> pumpWidget(WidgetTester tester, TransactionType type) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionInputForm(transactionType: type),
        ),
      ),
    );
  }

  // 指定したキーのボタンからラベルテキストを取得する関数
  String? getTextFromButton(WidgetTester tester, String key) {
    final finder = find.byKey(Key(key));
    final labelText = tester.widget<Text>(
      find.descendant(
        of: finder,
        matching: find.byType(Text),
      )
    );
    return labelText.data;
  }

  // DateTimeを日本語用のフォーマットに変換する関数
  String formatDateTime(DateTime date) {
    final List<String> weekdays = ['月', '火', '水', '木', '金', '土', '日'];
    return '${date.year}年 ${date.month}月 ${date.day}日 (${weekdays[date.weekday - 1]})';
  }

  group('日付選択が正しくできる', () {
    for (final type in TransactionType.values) {
      testWidgets('${type.label}: 最初に表示された時の日付が今日になっている', (tester) async {
        final DateTime now = DateTime.now();

        await pumpWidget(tester, type);
        expect(getTextFromButton(tester, 'show_date_picker_button'), formatDateTime(now));
      });

      testWidgets('${type.label}: 前の日ボタンを押すと日付が昨日の日付になる', (tester) async {
        final DateTime prev = DateTime.now().subtract(const Duration(days: 1));

        await pumpWidget(tester, type);
        await tester.tap(find.byKey(const Key('select_previous_day_button')));
        await tester.pumpAndSettle();
        expect(getTextFromButton(tester, 'show_date_picker_button'), formatDateTime(prev));
      });

      testWidgets('${type.label}: 次の日ボタンを押すと日付が明日の日付になる', (tester) async {
        final DateTime next = DateTime.now().add(const Duration(days: 1));

        await pumpWidget(tester, type);
        await tester.tap(find.byKey(const Key('select_next_day_button')));
        await tester.pumpAndSettle();
        expect(getTextFromButton(tester, 'show_date_picker_button'), formatDateTime(next));
      });

      testWidgets('${type.label}: DatePickerで日付を選択してOKを押すと選択した日付に変わる', (tester) async {
        final DateTime now = DateTime.now();
        // どの月でも確実に存在し、かつ今日と異なる日を同じ月内から選ぶ
        final int targetDay = now.day == 15 ? 16 : 15;
        final DateTime expectedDate = DateTime(now.year, now.month, targetDay);

        await pumpWidget(tester, type);
        await tester.tap(find.byKey(const Key('show_date_picker_button')));
        await tester.pumpAndSettle();

        final dialogFinder = find.byType(DatePickerDialog);
        expect(dialogFinder, findsOneWidget);

        // ダイアログ内から対象の日付セルとOKボタンをタップする
        // ロケール設定に依存しないよう MaterialLocalizations からボタン文言を取得する
        final localizations = MaterialLocalizations.of(tester.element(dialogFinder));
        await tester.tap(find.descendant(of: dialogFinder, matching: find.text('$targetDay')),);
        await tester.pumpAndSettle();
        await tester.tap(find.descendant(of: dialogFinder, matching: find.text(localizations.okButtonLabel)),);
        await tester.pumpAndSettle();

        expect(dialogFinder, findsNothing);
        expect(getTextFromButton(tester, 'show_date_picker_button'), formatDateTime(expectedDate));
      });

      testWidgets('${type.label}: DatePickerで日付を選択してもキャンセルすると元の日付のままになる', (tester) async {
        final DateTime now = DateTime.now();
        final int targetDay = now.day == 15 ? 16 : 15;

        await pumpWidget(tester, type);
        await tester.tap(find.byKey(const Key('show_date_picker_button')));
        await tester.pumpAndSettle();

        final dialogFinder = find.byType(DatePickerDialog);
        expect(dialogFinder, findsOneWidget);

        final localizations = MaterialLocalizations.of(tester.element(dialogFinder));
        await tester.tap(find.descendant(of: dialogFinder, matching: find.text('$targetDay')),);
        await tester.pumpAndSettle();
        await tester.tap(find.descendant(of: dialogFinder, matching: find.text(localizations.cancelButtonLabel)),);
        await tester.pumpAndSettle();

        expect(dialogFinder, findsNothing);
        expect(getTextFromButton(tester, 'show_date_picker_button'), formatDateTime(now));
      });

      testWidgets('${type.label}: 変更済みの日付がDatePickerの初期選択日に引き継がれる', (tester) async {
        final DateTime prev = DateTime.now().subtract(const Duration(days: 1));

        await pumpWidget(tester, type);
        await tester.tap(find.byKey(const Key('select_previous_day_button')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('show_date_picker_button')));
        await tester.pumpAndSettle();

        final dialog = tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
        expect(DateUtils.isSameDay(dialog.initialDate, prev), isTrue);
      });
    }
  });
}
