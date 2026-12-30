import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:subcategory_household_accounts/src/data/data.dart';

void main() {
  // Windows / macOS / Linux 上の `flutter test` で SQLite を動作させるための FFI 初期化
  setUpAll(() {
    sqfliteFfiInit();
  });

  late DatabaseHelper dbHelper;
  late HouseholdAccountRepository repository;

  setUp(() {
    dbHelper = DatabaseHelper.forTesting(
      databaseFactory: databaseFactoryFfi,
    );
    repository = HouseholdAccountRepository(databaseHelper: dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  test('各テーブルのカラム定義と順番が仕様通りであること', () async {
    final db = await dbHelper.database;

    Future<List<String>> columnNames(String table) async {
      final rows = await db.rawQuery('PRAGMA table_info($table)');
      return rows.map((row) => row['name'] as String).toList();
    }

    expect(await columnNames(DatabaseConstants.tableTransactionTypes), [
      'id',
      'name',
    ]);
    expect(await columnNames(DatabaseConstants.tableCategories), [
      'id',
      'name',
      'transaction_type_id',
      'icon_name',
      'color',
      'sort_order',
    ]);
    expect(await columnNames(DatabaseConstants.tableSubcategories), [
      'id',
      'name',
      'category_id',
      'icon_name',
      'sort_order',
    ]);
    expect(await columnNames(DatabaseConstants.tableTransactions), [
      'id',
      'amount',
      'transaction_date',
      'category_id',
      'subcategory_id',
      'memo',
    ]);
    expect(await columnNames(DatabaseConstants.tableFixedTransactions), [
      'id',
      'amount',
      'category_id',
      'subcategory_id',
      'memo',
      'cycle',
      'start_date',
      'end_date',
      'execution_day',
      'execution_month',
      'last_generated_date',
    ]);
    expect(await columnNames(DatabaseConstants.tableAppSettings), [
      'key',
      'value',
    ]);
  });

  test('初回作成時に初期データ(大カテゴリ・未分類)のみ投入され、設定テーブルは空であること', () async {
    final expenseCategories = await repository.getCategories(
      transactionType: TransactionType.expense,
    );
    final incomeCategories = await repository.getCategories(
      transactionType: TransactionType.income,
    );

    expect(expenseCategories.length, 1);
    expect(expenseCategories.first.id, DefaultCategoryIds.unclassifiedExpenseCategory);
    expect(expenseCategories.first.name, '未分類');
    expect(expenseCategories.first.iconName, 'menu');
    expect(expenseCategories.first.color, '#303030');
    expect(expenseCategories.first.sortOrder, isNull);

    expect(incomeCategories.length, 1);
    expect(incomeCategories.first.id, DefaultCategoryIds.unclassifiedIncomeCategory);
    expect(incomeCategories.first.name, '未分類');

    final expenseSubs = await repository.getSubcategories(
      categoryId: DefaultCategoryIds.unclassifiedExpenseCategory,
    );
    final incomeSubs = await repository.getSubcategories(
      categoryId: DefaultCategoryIds.unclassifiedIncomeCategory,
    );
    expect(expenseSubs.single.id, DefaultCategoryIds.unclassifiedExpenseSubcategory);
    expect(expenseSubs.single.name, '未分類');
    expect(expenseSubs.single.iconName, 'menu');
    expect(expenseSubs.single.sortOrder, isNull);
    expect(incomeSubs.single.id, DefaultCategoryIds.unclassifiedIncomeSubcategory);
    expect(incomeSubs.single.name, '未分類');

    // 金額・固定収支・設定テーブルは初期状態では空
    final transactions = await repository.getTransactionsByDateRange(
      startDate: DateTime(2000, 1, 1),
      endDate: DateTime(2100, 12, 31),
    );
    expect(transactions, isEmpty);
    expect(await repository.getFixedTransactions(), isEmpty);
    expect(await repository.getSetting(AppSettingKeys.initialBalance), isNull);
    expect(await repository.getSetting(AppSettingKeys.colorTheme), isNull);

    // 未登録時のデフォルト値取得はフォールバックされること
    expect(await repository.getInitialBalance(), 0);
  });

  test('中カテゴリ・小カテゴリ追加時に sort_order あり→NULL(未分類) の順に取得できること', () async {
    final foodId = await repository.insertCategory(
      const Category(
        name: '食費',
        transactionType: TransactionType.expense,
        iconName: 'local_dining',
        color: '#FFFF00',
        sortOrder: 1,
      ),
    );
    await repository.insertSubcategory(
      Subcategory(
        name: '外食',
        categoryId: foodId,
        iconName: 'restaurant',
        sortOrder: 1,
      ),
    );

    final expenseCategories = await repository.getCategories(
      transactionType: TransactionType.expense,
    );
    expect(expenseCategories.map((c) => c.name), ['食費', '未分類']);

    final foodSubs = await repository.getSubcategories(categoryId: foodId);
    expect(foodSubs.map((s) => s.name), ['外食']);
    expect(foodSubs.first.iconName, 'restaurant');
  });

  test('外部キー制約が有効で、存在しないカテゴリIDの登録が拒否されること', () async {
    final invalidTransaction = BudgetTransaction(
      amount: 1200,
      transactionDate: DateTime(2026, 12, 20),
      categoryId: 99999,
    );

    await expectLater(
      () => repository.insertTransaction(invalidTransaction),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('小カテゴリあり/なしの両方で金額データを登録・取得・更新・削除できること', () async {
    // 小カテゴリあり
    final idWithSub = await repository.insertTransaction(
      BudgetTransaction(
        amount: 700,
        transactionDate: DateTime(2026, 12, 20),
        categoryId: DefaultCategoryIds.unclassifiedExpenseCategory,
        subcategoryId: DefaultCategoryIds.unclassifiedExpenseSubcategory,
        memo: 'ラーメン代',
      ),
    );

    // 小カテゴリなし(NULL)
    final idWithoutSub = await repository.insertTransaction(
      BudgetTransaction(
        amount: 250000,
        transactionDate: DateTime(2026, 12, 21),
        categoryId: DefaultCategoryIds.unclassifiedIncomeCategory,
        subcategoryId: null,
        memo: null,
      ),
    );

    final list = await repository.getTransactionsByDateRange(
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 31),
    );
    expect(list.length, 2);
    expect(list.first.id, idWithoutSub);
    expect(list.first.subcategoryId, isNull);
    expect(list.last.id, idWithSub);
    expect(list.last.memo, 'ラーメン代');

    // 更新と削除の確認
    await repository.updateTransaction(
      list.last.copyWith(amount: 850, clearSubcategoryId: true),
    );
    final updated = (await repository.getTransactionsByDateRange(
      startDate: DateTime(2026, 12, 20),
      endDate: DateTime(2026, 12, 20),
    )).single;
    expect(updated.amount, 850);
    expect(updated.subcategoryId, isNull);

    await repository.deleteTransaction(idWithSub);
    final remaining = await repository.getTransactionsByDateRange(
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 31),
    );
    expect(remaining.length, 1);
  });

  test('小カテゴリ削除で小カテゴリがNULLになり、中カテゴリ削除で未分類へ付け替え＋小カテゴリがNULLになること', () async {
    final foodId = await repository.insertCategory(
      const Category(
        name: '食費',
        transactionType: TransactionType.expense,
        iconName: 'local_dining',
        color: '#FFFF00',
        sortOrder: 1,
      ),
    );
    final eatingOutId = await repository.insertSubcategory(
      Subcategory(
        name: '外食',
        categoryId: foodId,
        iconName: 'restaurant',
        sortOrder: 1,
      ),
    );
    final homeCookingId = await repository.insertSubcategory(
      Subcategory(
        name: '自炊',
        categoryId: foodId,
        iconName: 'kitchen',
        sortOrder: 2,
      ),
    );

    // 1. 小カテゴリを削除すると、紐づく金額データ・固定収支の subcategory_id が NULL になる
    await repository.insertTransaction(
      BudgetTransaction(
        amount: 2000,
        transactionDate: DateTime(2026, 12, 22),
        categoryId: foodId,
        subcategoryId: eatingOutId,
      ),
    );
    await repository.deleteSubcategory(eatingOutId);
    final txAfterSubDelete = (await repository.getTransactionsByDateRange(
      startDate: DateTime(2026, 12, 22),
      endDate: DateTime(2026, 12, 22),
    )).single;
    expect(txAfterSubDelete.categoryId, foodId);
    expect(txAfterSubDelete.subcategoryId, isNull);

    // 2. 支出の中カテゴリを削除すると、紐づく金額データ・固定収支の中カテゴリが「支出の未分類(ID:1)」になり、
    //    小カテゴリはすべて NULL、さらに配下の小カテゴリ定義も削除される
    await repository.insertTransaction(
      BudgetTransaction(
        amount: 1500,
        transactionDate: DateTime(2026, 12, 23),
        categoryId: foodId,
        subcategoryId: homeCookingId,
      ),
    );
    await repository.insertFixedTransaction(
      FixedTransaction(
        amount: 3000,
        categoryId: foodId,
        subcategoryId: homeCookingId,
        memo: '食材定期便',
        cycle: FixedTransactionCycle.monthly,
        startDate: DateTime(2026, 12, 1),
        executionDay: 1,
      ),
    );

    await repository.deleteCategory(foodId);

    final txListAfterCatDelete = await repository.getTransactionsByDateRange(
      startDate: DateTime(2026, 12, 22),
      endDate: DateTime(2026, 12, 23),
    );
    expect(txListAfterCatDelete.length, 2);
    for (final tx in txListAfterCatDelete) {
      expect(tx.categoryId, DefaultCategoryIds.unclassifiedExpenseCategory);
      expect(tx.subcategoryId, isNull);
    }

    final fixedAfterCatDelete = (await repository.getFixedTransactions()).single;
    expect(
      fixedAfterCatDelete.categoryId,
      DefaultCategoryIds.unclassifiedExpenseCategory,
    );
    expect(fixedAfterCatDelete.subcategoryId, isNull);
    expect(await repository.getSubcategories(categoryId: foodId), isEmpty);

    // 3. 収入の中カテゴリを削除すると「収入の未分類(ID:2)」に付け替わり、小カテゴリは NULL になる
    final salaryId = await repository.insertCategory(
      const Category(
        name: '給料',
        transactionType: TransactionType.income,
        iconName: 'kid_star',
        color: '#00FFFF',
        sortOrder: 1,
      ),
    );
    final bonusId = await repository.insertSubcategory(
      Subcategory(
        name: 'ボーナス',
        categoryId: salaryId,
        iconName: 'star',
        sortOrder: 1,
      ),
    );
    await repository.insertTransaction(
      BudgetTransaction(
        amount: 300000,
        transactionDate: DateTime(2026, 12, 25),
        categoryId: salaryId,
        subcategoryId: bonusId,
      ),
    );
    await repository.deleteCategory(salaryId);

    final incomeTxAfterDelete = (await repository.getTransactionsByDateRange(
      startDate: DateTime(2026, 12, 25),
      endDate: DateTime(2026, 12, 25),
    )).single;
    expect(
      incomeTxAfterDelete.categoryId,
      DefaultCategoryIds.unclassifiedIncomeCategory,
    );
    expect(incomeTxAfterDelete.subcategoryId, isNull);

    // 4. 「未分類」中カテゴリ・小カテゴリ自体は削除できないこと
    await expectLater(
      () => repository.deleteCategory(
        DefaultCategoryIds.unclassifiedExpenseCategory,
      ),
      throwsArgumentError,
    );
    await expectLater(
      () => repository.deleteSubcategory(
        DefaultCategoryIds.unclassifiedExpenseSubcategory,
      ),
      throwsArgumentError,
    );
  });

  test('固定収支(monthly / yearly)と設定値(初期金額・カラーテーマ)の読み書きができること', () async {
    final foodId = await repository.insertCategory(
      const Category(
        name: '食費',
        transactionType: TransactionType.expense,
        iconName: 'local_dining',
        color: '#FFFF00',
        sortOrder: 1,
      ),
    );
    final salaryId = await repository.insertCategory(
      const Category(
        name: '給料',
        transactionType: TransactionType.income,
        iconName: 'kid_star',
        color: '#00FFFF',
        sortOrder: 1,
      ),
    );
    final bonusId = await repository.insertSubcategory(
      Subcategory(
        name: 'ボーナス',
        categoryId: salaryId,
        iconName: 'star',
        sortOrder: 1,
      ),
    );

    final monthlyId = await repository.insertFixedTransaction(
      FixedTransaction(
        amount: 780,
        categoryId: foodId,
        subcategoryId: null,
        memo: '音楽サブスク',
        cycle: FixedTransactionCycle.monthly,
        startDate: DateTime(2026, 12, 28),
        endDate: null,
        executionDay: 28,
        executionMonth: null,
        lastGeneratedDate: DateTime(2026, 12, 28),
      ),
    );

    await repository.insertFixedTransaction(
      FixedTransaction(
        amount: 10000,
        categoryId: salaryId,
        subcategoryId: bonusId,
        memo: 'おこづかい',
        cycle: FixedTransactionCycle.yearly,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2027, 12, 31),
        executionDay: 1,
        executionMonth: 12,
        lastGeneratedDate: DateTime(2026, 12, 1),
      ),
    );

    final fixedList = await repository.getFixedTransactions();
    expect(fixedList.length, 2);
    // executionDay 昇順(1日 → 28日)
    expect(fixedList.first.cycle, FixedTransactionCycle.yearly);
    expect(fixedList.first.executionMonth, 12);
    expect(fixedList.first.endDate, DateTime(2027, 12, 31));
    expect(fixedList.last.id, monthlyId);
    expect(fixedList.last.cycle, FixedTransactionCycle.monthly);
    expect(fixedList.last.executionMonth, isNull);
    expect(fixedList.last.endDate, isNull);

    // 設定値の更新確認
    await repository.setInitialBalance(10000);
    expect(await repository.getInitialBalance(), 10000);
  });
}
