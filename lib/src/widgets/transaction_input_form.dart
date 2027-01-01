import 'package:flutter/material.dart';

import '../data/data.dart';

/// 収支(支出・収入)の登録および編集で共通利用する入力フォーム。
///
/// 親画面([AmountInputScreen])のタブ切り替え時は、このウィジェットのインスタンス自体は
/// 破棄せず [transactionType] のみを差し替えて渡す想定。
/// これにより、タブを切り替えても金額・日付・メモの入力内容を引き継ぎつつ、
/// カテゴリ選択だけを切り替えることができる。
class TransactionInputForm extends StatefulWidget {
  const TransactionInputForm({
    super.key,
    required this.transactionType,
    this.initialTransaction,
    this.onSaved,
  });

  /// 現在選択中の大カテゴリ(支出 or 収入)
  final TransactionType transactionType;

  /// 編集対象の収支データ。null の場合は新規登録モードとして扱う。
  final BudgetTransaction? initialTransaction;

  /// 保存完了時に親画面へ通知するコールバック(編集時の画面クローズ等に使用)
  final VoidCallback? onSaved;

  /// 編集モードかどうか
  bool get isEditMode => initialTransaction != null;

  @override
  State<TransactionInputForm> createState() => _TransactionInputFormState();
}

class _TransactionInputFormState extends State<TransactionInputForm> {
  late DateTime _transactionDate;
  late final TextEditingController _amountController;
  late final TextEditingController _memoController;
  late int _selectedCategoryId;
  int? _selectedSubcategoryId;

  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  int _selectedDay = DateTime.now().day;
  int _dayIndex = 0;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTransaction;
    final now = DateTime.now();

    // 編集時は既存データを初期値として反映し、新規時は今日の日付・未分類で初期化する
    _transactionDate =
        initial?.transactionDate ?? DateTime(now.year, now.month, now.day);
    _amountController = TextEditingController(
      text: initial != null ? initial.amount.toString() : '',
    );
    _memoController = TextEditingController(text: initial?.memo ?? '');
    _selectedCategoryId =
        initial?.categoryId ??
        _defaultUnclassifiedCategoryId(widget.transactionType);
    _selectedSubcategoryId = initial?.subcategoryId;
  }

  @override
  void didUpdateWidget(covariant TransactionInputForm oldWidget) {
    super.didUpdateWidget(oldWidget);

    // 支出 ⇔ 収入のタブが切り替わったら、金額・日付・メモは保持したまま
    // カテゴリ選択だけ新しい大カテゴリの「未分類」へリセットする
    if (oldWidget.transactionType != widget.transactionType) {
      _resetCategorySelection(widget.transactionType);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  /// 指定された大カテゴリに対応する「未分類」中カテゴリIDを返す。
  int _defaultUnclassifiedCategoryId(TransactionType type) {
    return switch (type) {
      TransactionType.expense => DefaultCategoryIds.unclassifiedExpenseCategory,
      TransactionType.income => DefaultCategoryIds.unclassifiedIncomeCategory,
    };
  }

  /// タブ切り替え時に中カテゴリ・小カテゴリの選択状態を初期化する。
  void _resetCategorySelection(TransactionType type) {
    _selectedCategoryId = _defaultUnclassifiedCategoryId(type);
    _selectedSubcategoryId = null;
    // TODO: 次ステップで新しい transactionType のカテゴリ一覧をDBから再取得する
  }

  /// 現在の入力値から保存用の [BudgetTransaction] モデルを組み立てる。
  /// 編集モードの場合は既存レコードの id を引き継ぐ。
  BudgetTransaction buildTransaction(int amount) {
    final trimmedMemo = _memoController.text.trim();
    return BudgetTransaction(
      id: widget.initialTransaction?.id,
      amount: amount,
      transactionDate: _transactionDate,
      categoryId: _selectedCategoryId,
      subcategoryId: _selectedSubcategoryId,
      memo: trimmedMemo.isEmpty ? null : trimmedMemo,
    );
  }

  /// 新規登録の完了後に金額・メモをクリアし、連続入力できる状態へ戻す。
  void resetAfterCreate() {
    setState(() {
      _amountController.clear();
      _memoController.clear();
    });
  }

  // 選択された日付を_dayIndexを加算した値に更新する
  void updateSelectedDate() {
    DateTime now = DateTime.now();
    DateTime selectedDate = now.add(Duration(days: _dayIndex));
    _selectedYear = selectedDate.year;
    _selectedMonth = selectedDate.month;
    _selectedDay = selectedDate.day;
  }

  @override
  Widget build(BuildContext context) {
    final modeLabel = widget.isEditMode ? '編集' : '新規登録';

    // TODO: 各入力項目(日付・金額・中カテゴリ・小カテゴリ・メモ・登録/更新ボタン)を実装する
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(height: 10,),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: 20,),
              IconButton(
                icon: Icon(Icons.navigate_before),
                onPressed: () {
                  _dayIndex--;
                  setState(() {
                    updateSelectedDate();
                  });
                },
              ),
              Spacer(),
              ElevatedButton(
                onPressed: () {
                  // TODO: 日付選択ビューを実装する
                },
                child: Text('$_selectedYear年 $_selectedMonth月 $_selectedDay日'),
              ),
              Spacer(),
              IconButton(
                icon: Icon(Icons.navigate_next),
                onPressed: () {
                  _dayIndex++;
                  setState(() {
                    updateSelectedDate();
                  });
                },
              ),
              SizedBox(width: 20,),
            ],
          ),
          Divider(),
          Spacer(),
          Text('${widget.transactionType.label}（$modeLabel）'),
          Text('中カテゴリID: $_selectedCategoryId'),
          Spacer(),
        ],
      ),
    );
  }
}
