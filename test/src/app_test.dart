import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:subcategory_household_accounts/src/app.dart';
import 'package:subcategory_household_accounts/src/screens/amount_input_screen.dart';
import 'package:subcategory_household_accounts/src/screens/calendar_screen.dart';
import 'package:subcategory_household_accounts/src/screens/graph_screen.dart';
import 'package:subcategory_household_accounts/src/screens/setting_screen.dart';
import 'package:subcategory_household_accounts/src/screens/statistics_screen.dart';

void main() {
  // テスト用の仮想のアプリ画面を作成する関数
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SubcategoryHouseholdAccounts(),
      ),
    );
  }

  // 指定したラベル文字列のウィジェットを検索するFinderを返す関数
  Finder navItem(String label) => find.descendant(
    of: find.byType(BottomNavigationBar),
    matching: find.text(label),
  );

  // BottomNavigationBarの現在選択中のタブ番号を取得し返す関数
  int currentIndex(WidgetTester tester) => tester
      .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
      .currentIndex;

  group('下部バーによる画面切り替え', () {
    testWidgets('初期表示では入力画面が表示され、currentIndexは0である', (tester) async {
      await pumpApp(tester);

      expect(currentIndex(tester), 0);
      expect(find.byType(AmountInputScreen), findsOneWidget);
      expect(find.byType(CalendarScreen), findsNothing);
      expect(find.byType(GraphScreen), findsNothing);
      expect(find.byType(StatisticsScreen), findsNothing);
      expect(find.byType(SettingScreen), findsNothing);
    });

    testWidgets('各タブをタップすると対応する画面に切り替わる', (tester) async {
      await pumpApp(tester);

      final cases = <(int index, String label, Type screenType)>[
        (1, 'カレンダー', CalendarScreen),
        (2, 'グラフ', GraphScreen),
        (3, '統計', StatisticsScreen),
        (4, '設定', SettingScreen),
        (0, '入力', AmountInputScreen),
      ];

      // それぞれの画面を選択し、正しいウィジェットのみが描画されていることを確認する
      for (final (index, label, screenType) in cases) {
        await tester.tap(navItem(label));
        await tester.pump();

        expect(currentIndex(tester), index);
        expect(find.byType(screenType), findsOneWidget);

        // 選択中以外の画面が描画されていないことも確認
        for (final (_, _, otherType) in cases) {
          if (otherType != screenType) {
            expect(find.byType(otherType), findsNothing);
          }
        }
      }
    });

    testWidgets('選択中のタブを再タップしても表示が変わらない', (tester) async {
      await pumpApp(tester);

      // 1回目のタップ
      await tester.tap(navItem('グラフ'));
      await tester.pump();
      expect(currentIndex(tester), 2);
      expect(find.byType(GraphScreen), findsOneWidget);

      // 2回目のタップ
      await tester.tap(navItem('グラフ'));
      await tester.pump();
      expect(currentIndex(tester), 2);
      expect(find.byType(GraphScreen), findsOneWidget);
    });
  });
}