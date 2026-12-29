import 'package:flutter/material.dart';

import 'screens/amount_input_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/graph_screen.dart';
import 'screens/statistics_screen.dart';
import 'screens/setting_screen.dart';

class SubcategoryHouseholdAccounts extends StatefulWidget {
  const SubcategoryHouseholdAccounts({super.key});

  @override
  State<SubcategoryHouseholdAccounts> createState() => _SubcategoryHouseholdAccountsState();
}

class _SubcategoryHouseholdAccountsState extends State<SubcategoryHouseholdAccounts> {
  static const _screens = [
    AmountInputScreen(),
    CalendarScreen(),
    GraphScreen(),
    StatisticsScreen(),
    SettingScreen()
  ];
  int _screenSelectedIndex = 0;

  void _onBottomNavigationTaped(int index) {
    setState(() {
      _screenSelectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_screenSelectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _screenSelectedIndex,
        items: [
          BottomNavigationBarItem(icon: Icon(Icons.edit), label: '入力'),
          BottomNavigationBarItem(icon: Icon(Icons.calendar_today), label: 'カレンダー'),
          BottomNavigationBarItem(icon: Icon(Icons.incomplete_circle), label: 'グラフ'),
          BottomNavigationBarItem(icon: Icon(Icons.stacked_bar_chart), label: '統計'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: '設定'),
        ],
        onTap: _onBottomNavigationTaped,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }
}

