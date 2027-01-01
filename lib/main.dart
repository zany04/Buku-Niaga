import 'package:flutter/material.dart';

import 'models/booking.dart';
import 'screens/finance_screen.dart';
import 'screens/menu_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/settings_screen.dart';
import 'services/database_service.dart';
import 'services/notification_service.dart';
import 'services/prefs_service.dart';
import 'theme/app_theme.dart';
import 'services/business_profile_service.dart';
import 'widgets/modal_awal_guide.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await NotificationService.instance.init();
  } catch (e) {
    debugPrint('Notification init skipped: $e');
  }

  try {
    await BusinessProfileService.instance.init();
  } catch (e) {
    debugPrint('Business profile init skipped: $e');
  }

  runApp(const DapurIbuWanieApp());
}


class DapurIbuWanieApp extends StatelessWidget {
  const DapurIbuWanieApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BukuNiaga',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _ordersKey = GlobalKey<OrdersScreenState>();
  final _menuKey = GlobalKey<MenuScreenState>();
  final _financeKey = GlobalKey<FinanceScreenState>();

  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncRemindersOnStart();
      _showModalAwalGuide();
    });
  }

  Future<void> _showModalAwalGuide() async {
    final initialBudget = await PrefsService.instance.getInitialBudget();
    if (!mounted) return;

    await ModalAwalGuide.maybeShow(
      context: context,
      hasModalAwal: initialBudget > 0,
      onSetupNow: () => _onDestinationSelected(2),
    );
  }

  Future<void> _syncRemindersOnStart() async {
    final enabled = await PrefsService.instance.getRemindersEnabled();
    if (!enabled) return;

    await NotificationService.instance.requestPermissions();
    final activeBookings = await DatabaseService.instance.getBookings(
      status: BookingStatus.processing,
    );
    await NotificationService.instance.rescheduleAllActive(activeBookings);
  }

  Future<void> _openSettings() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
    _ordersKey.currentState?.reload();
    _financeKey.currentState?.reload();
  }

  void _onDestinationSelected(int index) {
    setState(() => _currentIndex = index);
    if (index == 0) {
      _ordersKey.currentState?.reload();
    } else if (index == 1) {
      _menuKey.currentState?.reload();
    } else if (index == 2) {
      _financeKey.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          OrdersScreen(
            key: _ordersKey,
            onOpenSettings: _openSettings,
            onDataChanged: () => _financeKey.currentState?.reload(),
          ),
          MenuScreen(
            key: _menuKey,
            onOpenSettings: _openSettings,
            onDataChanged: () => _ordersKey.currentState?.reload(),
          ),
          FinanceScreen(
            key: _financeKey,
            onOpenSettings: _openSettings,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Pesanan',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Menu',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Kewangan',
          ),
        ],
      ),
    );
  }
}
