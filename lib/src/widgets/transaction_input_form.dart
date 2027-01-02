import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

  DateTime _selectedDate = DateTime.now();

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

  /// 日付を選択するdatePickerを表示する
  Future<void> _showDatePicker(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  /// DateTimeから曜日の文字列を得る関数
  String _getWeekdayStr(DateTime date) {
    final List<String> weekdays = ['月', '火', '水', '木', '金', '土', '日'];
    return weekdays[_selectedDate.weekday - 1];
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
          // 日付選択ウィジェット
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: 20,),
              IconButton(
                key: Key('select_previous_day_button'),
                icon: Icon(Icons.navigate_before),
                onPressed: () {
                  setState(() {
                    _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                  });
                },
              ),
              Spacer(),
              ElevatedButton(
                key: Key('show_date_picker_button'),
                onPressed: () {
                  _showDatePicker(context);
                },
                child: Text(
                  '${_selectedDate.year}年 ${_selectedDate.month}月 ${_selectedDate.day}日 (${_getWeekdayStr(_selectedDate)})'
                ),
              ),
              Spacer(),
              IconButton(
                key: Key('select_next_day_button'),
                icon: Icon(Icons.navigate_next),
                onPressed: () {
                  setState(() {
                    _selectedDate = _selectedDate.add(const Duration(days: 1));
                  });
                },
              ),
              SizedBox(width: 20,),
            ],
          ),
          Divider(),
          // 金額入力欄
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: 15,),
              Text('金額'),
              SizedBox(width: 20,),
              Expanded(
                child: TextFormField(
                  textAlign: TextAlign.right,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly
                  ],
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    hintText: '0',
                    hintStyle: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
              SizedBox(width: 15,),
            ],
          ),
          Spacer(),
          Text('${widget.transactionType.label}（$modeLabel）'),
          Text('中カテゴリID: $_selectedCategoryId'),
          Spacer(),
        ],
      ),
    );
  }
}
