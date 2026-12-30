import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/booking.dart';
import '../models/expense.dart';
import '../models/menu_item.dart';
import '../utils/formatters.dart';
import 'prefs_service.dart';

class FinanceSummary {
  final double initialBudget;
  final double currentBalance; // Always all-time wallet balance
  final double completedSales;
  final double forfeitedDeposits;
  final double totalSales;
  final double totalExpenses;
  final double profitOrLoss;
  final double activeDeposits; // Deposits held on active bookings
  final int completedOrderCount;
  final int forfeitedCancelCount;

  const FinanceSummary({
    required this.initialBudget,
    required this.currentBalance,
    required this.completedSales,
    required this.forfeitedDeposits,
    required this.totalSales,
    required this.totalExpenses,
    required this.profitOrLoss,
    required this.activeDeposits,
    required this.completedOrderCount,
    required this.forfeitedCancelCount,
  });
}

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  static const String _dbName = 'ibu_wanie_sobri.db';
  static const int _dbVersion = 1;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    return openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE menu_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        base_qty REAL NOT NULL,
        unit TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE bookings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        fulfillment_type TEXT NOT NULL,
        delivery_fee REAL NOT NULL DEFAULT 0,
        due_date_time TEXT NOT NULL,
        deposit REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL,
        deposit_action TEXT NOT NULL DEFAULT 'none',
        created_at TEXT NOT NULL,
        completed_at TEXT,
        cancelled_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE booking_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        booking_id INTEGER NOT NULL,
        menu_item_id INTEGER,
        item_name TEXT NOT NULL,
        unit TEXT NOT NULL,
        base_qty REAL NOT NULL,
        unit_price REAL NOT NULL,
        ordered_qty REAL NOT NULL,
        subtotal REAL NOT NULL,
        FOREIGN KEY (booking_id) REFERENCES bookings(id) ON DELETE CASCADE,
        FOREIGN KEY (menu_item_id) REFERENCES menu_items(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        expense_date TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_bookings_status_due ON bookings(status, due_date_time)',
    );
    await db.execute(
      'CREATE INDEX idx_expenses_date ON expenses(expense_date)',
    );
  }

  // ---------------- MENU ----------------

  Future<List<MenuItem>> getMenuItems() async {
    final db = await database;
    final rows = await db.query(
      'menu_items',
      orderBy: 'LOWER(name) ASC',
    );
    return rows.map(MenuItem.fromMap).toList();
  }

  Future<int> insertMenuItem(MenuItem item) async {
    final db = await database;
    return db.insert('menu_items', item.toMap());
  }

  Future<int> updateMenuItem(MenuItem item) async {
    final db = await database;
    return db.update(
      'menu_items',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<int> deleteMenuItem(int id) async {
    final db = await database;
    return db.delete('menu_items', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- BOOKINGS ----------------

  Future<List<Booking>> getBookings({BookingStatus? status}) async {
    final db = await database;

    final orderBy = status == BookingStatus.processing
        ? 'due_date_time ASC'
        : 'due_date_time DESC';

    final bookingRows = await db.query(
      'bookings',
      where: status != null ? 'status = ?' : null,
      whereArgs: status != null ? [status.dbValue] : null,
      orderBy: orderBy,
    );

    if (bookingRows.isEmpty) return [];

    final bookingIds = bookingRows.map((r) => r['id'] as int).toList();
    final placeholders = List.filled(bookingIds.length, '?').join(',');
    final itemRows = await db.query(
      'booking_items',
      where: 'booking_id IN ($placeholders)',
      whereArgs: bookingIds,
      orderBy: 'id ASC',
    );

    final itemsByBooking = <int, List<BookingItem>>{};
    for (final row in itemRows) {
      final item = BookingItem.fromMap(row);
      final bId = item.bookingId;
      if (bId != null) {
        itemsByBooking.putIfAbsent(bId, () => []).add(item);
      }
    }

    return bookingRows.map((row) {
      final id = row['id'] as int;
      return Booking.fromMap(row, items: itemsByBooking[id] ?? const []);
    }).toList();
  }

  Future<int> insertBooking(Booking booking) async {
    final db = await database;
    return db.transaction((txn) async {
      final bookingId = await txn.insert('bookings', booking.toMap());
      for (final item in booking.items) {
        await txn.insert(
          'booking_items',
          item.toMap(overrideBookingId: bookingId),
        );
      }
      return bookingId;
    });
  }

  Future<void> updateBooking(Booking booking) async {
    if (booking.id == null) return;
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        'bookings',
        booking.toMap(),
        where: 'id = ?',
        whereArgs: [booking.id],
      );
      await txn.delete(
        'booking_items',
        where: 'booking_id = ?',
        whereArgs: [booking.id],
      );
      for (final item in booking.items) {
        await txn.insert(
          'booking_items',
          item.toMap(overrideBookingId: booking.id),
        );
      }
    });
  }

  Future<void> updateBookingStatus({
    required int id,
    required BookingStatus status,
    DepositAction depositAction = DepositAction.none,
  }) async {
    final db = await database;
    final nowIso = DateTime.now().toIso8601String();

    final updates = <String, dynamic>{
      'status': status.dbValue,
      'deposit_action':
          status == BookingStatus.cancelled ? depositAction.dbValue : 'none',
      'completed_at': status == BookingStatus.completed ? nowIso : null,
      'cancelled_at': status == BookingStatus.cancelled ? nowIso : null,
    };

    await db.update(
      'bookings',
      updates,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteBooking(int id) async {
    final db = await database;
    return db.delete('bookings', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- EXPENSES ----------------

  Future<List<Expense>> getExpenses({String? monthKey}) async {
    final db = await database;
    final rows = await db.query(
      'expenses',
      where: monthKey != null ? "substr(expense_date, 1, 7) = ?" : null,
      whereArgs: monthKey != null ? [monthKey] : null,
      orderBy: 'expense_date DESC, id DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<int> insertExpense(Expense expense) async {
    final db = await database;
    return db.insert('expenses', expense.toMap());
  }

  Future<int> updateExpense(Expense expense) async {
    final db = await database;
    return db.update(
      'expenses',
      expense.toMap(),
      where: 'id = ?',
      whereArgs: [expense.id],
    );
  }

  Future<int> deleteExpense(int id) async {
    final db = await database;
    return db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------- FINANCE SUMMARY ----------------

  Future<List<String>> getAvailableMonths() async {
    final months = <String>{AppFormatters.monthKey(DateTime.now())};

    final bookings = await getBookings();
    for (final b in bookings) {
      if (b.status == BookingStatus.completed) {
        months.add(AppFormatters.monthKey(b.dueDateTime));
      } else if (b.isForfeitedDeposit && b.cancelledAt != null) {
        months.add(AppFormatters.monthKey(b.cancelledAt!));
      }
    }

    final expenses = await getExpenses();
    for (final e in expenses) {
      months.add(AppFormatters.monthKey(e.expenseDate));
    }

    final sorted = months.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  Future<FinanceSummary> getFinanceSummary({String? monthKey}) async {
    final initialBudget = await PrefsService.instance.getInitialBudget();
    final allBookings = await getBookings();
    final allExpenses = await getExpenses();

    double allTimeSales = 0;
    double allTimeExpenses = 0;
    double activeDeposits = 0;

    double periodCompletedSales = 0;
    double periodForfeitedDeposits = 0;
    double periodExpenses = 0;
    int periodCompletedCount = 0;
    int periodForfeitedCount = 0;

    for (final b in allBookings) {
      if (b.status == BookingStatus.processing) {
        activeDeposits += b.deposit;
      } else if (b.status == BookingStatus.completed) {
        allTimeSales += b.grandTotal;
        final matchesMonth = monthKey == null ||
            AppFormatters.monthKey(b.dueDateTime) == monthKey;
        if (matchesMonth) {
          periodCompletedSales += b.grandTotal;
          periodCompletedCount++;
        }
      } else if (b.isForfeitedDeposit) {
        allTimeSales += b.deposit;
        final cancelRef = b.cancelledAt ?? b.dueDateTime;
        final matchesMonth = monthKey == null ||
            AppFormatters.monthKey(cancelRef) == monthKey;
        if (matchesMonth) {
          periodForfeitedDeposits += b.deposit;
          periodForfeitedCount++;
        }
      }
    }

    for (final e in allExpenses) {
      allTimeExpenses += e.amount;
      final matchesMonth = monthKey == null ||
          AppFormatters.monthKey(e.expenseDate) == monthKey;
      if (matchesMonth) {
        periodExpenses += e.amount;
      }
    }

    final totalSales = periodCompletedSales + periodForfeitedDeposits;

    return FinanceSummary(
      initialBudget: initialBudget,
      currentBalance: initialBudget + allTimeSales - allTimeExpenses,
      completedSales: periodCompletedSales,
      forfeitedDeposits: periodForfeitedDeposits,
      totalSales: totalSales,
      totalExpenses: periodExpenses,
      profitOrLoss: totalSales - periodExpenses,
      activeDeposits: activeDeposits,
      completedOrderCount: periodCompletedCount,
      forfeitedCancelCount: periodForfeitedCount,
    );
  }
}
