import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:subcategory_household_accounts/src/data/data.dart';
import 'package:subcategory_household_accounts/src/screens/amount_input_screen.dart';
import 'package:subcategory_household_accounts/src/widgets/transaction_input_form.dart';

void main() {
  Future<void> pumpScreen(
    WidgetTester tester, {
    BudgetTransaction? initialTransaction,
    TransactionType? initialTransactionType,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AmountInputScreen(
          initialTransaction: initialTransaction,
          initialTransactionType: initialTransactionType,
        ),
      ),
    );
  }

  group('AmountInputScreen タブ切替と編集モード土台', () {
    testWidgets('新規登録モードでは初期表示が支出で、タップにより収入へ切り替えられる', (tester) async {
      await pumpScreen(tester);

      // 初期状態は支出(未分類ID = 1)
      expect(find.text('支出（新規登録）'), findsOneWidget);
      expect(
        find.text('中カテゴリID: ${DefaultCategoryIds.unclassifiedExpenseCategory}'),
        findsOneWidget,
      );

      final stateBeforeSwitch = tester.state(find.byType(TransactionInputForm));

      // 「収入」タブをタップして切り替え
      await tester.tap(find.widgetWithText(Tab, '収入'));
      await tester.pumpAndSettle();

      expect(find.text('収入（新規登録）'), findsOneWidget);
      expect(
        find.text('中カテゴリID: ${DefaultCategoryIds.unclassifiedIncomeCategory}'),
        findsOneWidget,
      );

      // タブ切り替え後もフォームの State が維持されていること(金額・日付・メモ引継ぎの前提)
      final stateAfterSwitch = tester.state(find.byType(TransactionInputForm));
      expect(identical(stateBeforeSwitch, stateAfterSwitch), isTrue);
    });

    testWidgets('横スワイプではタブが切り替わらない(タップのみ)', (tester) async {
      await pumpScreen(tester);

      expect(find.text('支出（新規登録）'), findsOneWidget);

      await tester.fling(
        find.byType(TransactionInputForm),
        const Offset(-300, 0),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.text('支出（新規登録）'), findsOneWidget);
      expect(find.text('収入（新規登録）'), findsNothing);
    });

    testWidgets('編集モードでは対象データの種別タブとカテゴリIDで初期表示され、タブ切替も可能', (tester) async {
      final editingTransaction = BudgetTransaction(
        id: 42,
        amount: 250000,
        transactionDate: DateTime(2026, 12, 25),
        categoryId: 10,
        subcategoryId: 20,
        memo: '12月分給与',
      );

      await pumpScreen(
        tester,
        initialTransaction: editingTransaction,
        initialTransactionType: TransactionType.income,
      );

      // 初期状態は収入タブ・編集モード・既存の中カテゴリID(10)
      final tabBar = tester.widget<TabBar>(find.byType(TabBar));
      expect(tabBar.controller?.index, TransactionType.income.index);
      expect(find.text('収入（編集）'), findsOneWidget);
      expect(find.text('中カテゴリID: 10'), findsOneWidget);

      // 編集モードでも「支出」タブへタップ切り替えでき、中カテゴリが支出の未分類(1)へ切り替わる
      await tester.tap(find.widgetWithText(Tab, '支出'));
      await tester.pumpAndSettle();

      expect(tabBar.controller?.index, TransactionType.expense.index);
      expect(find.text('支出（編集）'), findsOneWidget);
      expect(
        find.text('中カテゴリID: ${DefaultCategoryIds.unclassifiedExpenseCategory}'),
        findsOneWidget,
      );
    });
  });
}
