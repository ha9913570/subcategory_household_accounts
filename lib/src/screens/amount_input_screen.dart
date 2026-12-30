import 'package:flutter/material.dart';

import '../data/data.dart';
import '../widgets/transaction_input_form.dart';

/// 収支データの「新規登録」と「編集」の両方を担う画面。
///
/// - 新規登録時: `const AmountInputScreen()` として表示する。
/// - 編集時: `AmountInputScreen(initialTransaction: ..., initialTransactionType: ...)`
///   として呼び出す(編集完了時は `Navigator.pop(context, true)` で呼び出し元へ通知する)。
class AmountInputScreen extends StatefulWidget {
  const AmountInputScreen({
    super.key,
    this.initialTransaction,
    this.initialTransactionType,
  });

  /// 編集対象の収支データ。null の場合は新規登録モードになる。
  final BudgetTransaction? initialTransaction;

  /// 初期選択する大カテゴリ(支出 or 収入)。
  /// 編集時は対象データに紐づく中カテゴリの [TransactionType] を指定する。
  final TransactionType? initialTransactionType;

  /// 編集モードかどうか
  bool get isEditMode => initialTransaction != null;

  @override
  State<AmountInputScreen> createState() => _AmountInputScreenState();
}

class _AmountInputScreenState extends State<AmountInputScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late TransactionType _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialTransactionType ?? TransactionType.expense;

    // 編集モードで「収入」を開いた場合なども、最初から正しいタブが選択されるよう initialIndex を設定する
    _tabController = TabController(
      length: TransactionType.values.length,
      vsync: this,
      initialIndex: TransactionType.values.indexOf(_selectedType),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // タブをタップしたときだけ大カテゴリを切り替える(TabBarViewを使わないためスワイプ切替は発生しない)
  void _onTapTabBar(int index) {
    final nextType = TransactionType.values[index];
    if (_selectedType == nextType) {
      return;
    }
    setState(() {
      _selectedType = nextType;
    });
  }

  // 保存完了時の処理。編集モードでは前画面へ更新完了(true)を返して閉じる
  void _handleSaved() {
    if (widget.isEditMode && mounted) {
      Navigator.of(context).maybePop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: TabBar(
          controller: _tabController,
          indicatorColor: Colors.blue,
          onTap: _onTapTabBar,
          tabs: [
            Tab(text: TransactionType.expense.label),
            Tab(text: TransactionType.income.label),
          ],
        ),
      ),
      // タブごとに別ウィジェットへ差し替えず単一の TransactionInputForm に transactionType を渡すことで、
      // タブ切替時にフォームの State(金額・日付・メモ)を保持したままカテゴリだけを切り替えられる
      body: TransactionInputForm(
        transactionType: _selectedType,
        initialTransaction: widget.initialTransaction,
        onSaved: _handleSaved,
      ),
    );
  }
}
