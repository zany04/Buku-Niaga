import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../services/database_service.dart';
import '../services/prefs_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_logo.dart';
import '../widgets/finance_chart.dart';
import '../widgets/modal_awal_guide.dart';


class FinanceScreen extends StatefulWidget {
  final VoidCallback? onOpenSettings;
  final VoidCallback? onDataChanged;

  const FinanceScreen({
    super.key,
    this.onOpenSettings,
    this.onDataChanged,
  });

  @override
  State<FinanceScreen> createState() => FinanceScreenState();
}

class FinanceScreenState extends State<FinanceScreen> {
  bool _isLoading = true;
  bool _isMonthlyMode = false;
  String? _selectedMonth;
  List<String> _availableMonths = [];
  List<Expense> _expenses = [];
  FinanceSummary? _summary;
  bool _showModalAwalBanner = false;


  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    final months = await DatabaseService.instance.getAvailableMonths();
    final safeMonths =
        months.isEmpty ? [AppFormatters.monthKey(DateTime.now())] : months;

    String? activeMonth;
    if (_isMonthlyMode) {
      activeMonth = _selectedMonth != null &&
              safeMonths.contains(_selectedMonth)
          ? _selectedMonth
          : safeMonths.first;
    }

    final results = await Future.wait([
      DatabaseService.instance.getFinanceSummary(monthKey: activeMonth),
      DatabaseService.instance.getExpenses(monthKey: activeMonth),
    ]);

    final summary = results[0] as FinanceSummary;
    final hasModal = summary.initialBudget > 0;
    final showBanner = await ModalAwalGuide.shouldShowBanner(
      hasModalAwal: hasModal,
    );

    if (!mounted) return;
    setState(() {
      _availableMonths = safeMonths;
      _selectedMonth = activeMonth;
      _summary = summary;
      _expenses = results[1] as List<Expense>;
      _showModalAwalBanner = showBanner;
      _isLoading = false;
    });
  }

  Future<void> _setMonthlyMode(bool monthly) async {
    setState(() {
      _isMonthlyMode = monthly;
      if (monthly) {
        _selectedMonth ??= _availableMonths.isNotEmpty
            ? _availableMonths.first
            : AppFormatters.monthKey(DateTime.now());
      } else {
        _selectedMonth = null;
      }
    });
    await reload();
  }

  Future<void> _editInitialBudget() async {
    final currentBudget =
        _summary?.initialBudget ?? await PrefsService.instance.getInitialBudget();
    if (!mounted) return;

    final updatedBudget = await showDialog<double>(
      context: context,
      builder: (_) => _InitialBudgetDialog(initialValue: currentBudget),
    );

    if (updatedBudget == null) return;
    await PrefsService.instance.setInitialBudget(updatedBudget);
    await reload();
    widget.onDataChanged?.call();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Modal awal dikemas kini kepada ${AppFormatters.rm(updatedBudget)}.',
        ),
      ),
    );
  }

  Future<void> _openExpenseForm({Expense? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ExpenseFormSheet(existing: existing),
    );

    if (saved == true) {
      await reload();
      widget.onDataChanged?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Perbelanjaan berjaya direkodkan.'
                : 'Perbelanjaan berjaya dikemas kini.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteExpense(Expense expense) async {
    final id = expense.id;
    if (id == null) return;

    final noteLabel =
        expense.note.trim().isNotEmpty ? ' (${expense.note.trim()})' : '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Padam Perbelanjaan?'),
        content: Text(
          'Anda pasti mahu memadam rekod belanja sebanyak '
          '${AppFormatters.rm(expense.amount)}$noteLabel pada '
          '${AppFormatters.dateShort(expense.expenseDate)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.statusCancelled,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Padam'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await DatabaseService.instance.deleteExpense(id);
    await reload();
    widget.onDataChanged?.call();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Rekod perbelanjaan telah dipadam.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: [
            AppLogo(size: 36),
            SizedBox(width: 12),
            Text('Kewangan'),
          ],
        ),
        actions: [
          if (widget.onOpenSettings != null)
            IconButton(
              tooltip: 'Tetapan',
              icon: const Icon(Icons.settings_outlined),
              onPressed: widget.onOpenSettings,
            ),
        ],
      ),
      body: _isLoading || summary == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  if (_showModalAwalBanner)
                    ModalAwalGuideBanner(
                      onTapSetup: _editInitialBudget,
                      onDismiss: () async {
                        await ModalAwalGuide.dismissBanner();
                        if (!mounted) return;
                        setState(() => _showModalAwalBanner = false);
                      },
                    ),
                  _buildBalanceBanner(summary),
                  const SizedBox(height: 14),
                  _buildPeriodFilter(),
                  const SizedBox(height: 14),
                  _buildProfitLossCard(summary),
                  const SizedBox(height: 14),
                  _buildBreakdownRow(summary),
                  const SizedBox(height: 14),
                  FinanceComparisonChart(
                    initialBudget: summary.initialBudget,
                    totalExpenses: summary.totalExpenses,
                    totalSales: summary.totalSales,
                    isFilteredByMonth: _isMonthlyMode,
                  ),
                  const SizedBox(height: 18),
                  _buildExpensesHeader(),
                  const SizedBox(height: 10),
                  if (_expenses.isEmpty)
                    _buildEmptyExpensesCard()
                  else
                    ..._expenses.map(
                      (expense) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildExpenseCard(expense),
                      ),
                    ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_expense_fab',
        onPressed: () => _openExpenseForm(),
        icon: const Icon(Icons.add),
        label: const Text('Rekod Belanja'),
      ),
    );
  }

  Widget _buildBalanceBanner(FinanceSummary summary) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.maroon, AppTheme.maroonDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppTheme.gold,
                size: 19,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Baki Semasa (Semua Masa)',
                  style: TextStyle(
                    color: AppTheme.cream,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: _editInitialBudget,
                style: TextButton.styleFrom(foregroundColor: AppTheme.gold),
                child: const Text('Kemaskini'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            AppFormatters.rm(summary.currentBalance),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Modal Awal\n${AppFormatters.rm(summary.initialBudget)}',
                    style: const TextStyle(
                      color: AppTheme.cream,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(width: 1, height: 34, color: Colors.white24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Deposit Aktif\n${AppFormatters.rm(summary.activeDeposits)}',
                    style: const TextStyle(
                      color: AppTheme.cream,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodFilter() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: false,
                  label: Text('Semua Masa'),
                  icon: Icon(Icons.all_inclusive),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text('Bulanan'),
                  icon: Icon(Icons.calendar_month_outlined),
                ),
              ],
              selected: {_isMonthlyMode},
              onSelectionChanged: (selection) =>
                  _setMonthlyMode(selection.first),
            ),
            if (_isMonthlyMode) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedMonth,
                decoration: const InputDecoration(
                  labelText: 'Pilih Bulan',
                  prefixIcon: Icon(Icons.calendar_today_outlined),
                ),
                items: _availableMonths
                    .map(
                      (month) => DropdownMenuItem(
                        value: month,
                        child: Text(AppFormatters.monthLabel(month)),
                      ),
                    )
                    .toList(),
                onChanged: (month) async {
                  setState(() => _selectedMonth = month);
                  await reload();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProfitLossCard(FinanceSummary summary) {
    final profit = summary.profitOrLoss;
    final isProfit = profit >= 0;
    final color =
        isProfit ? AppTheme.statusCompleted : AppTheme.statusCancelled;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Untung / Rugi',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppFormatters.rm(profit),
              style: TextStyle(
                color: color,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              isProfit ? 'Keuntungan' : 'Kerugian',
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(FinanceSummary summary) {
    return Row(
      children: [
        Expanded(
          child: _breakdownCard(
            'Jualan Selesai',
            AppFormatters.rm(summary.completedSales),
            summary.completedOrderCount,
            Icons.check_circle_outline,
            AppTheme.statusCompleted,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _breakdownCard(
            'Deposit Dirampas',
            AppFormatters.rm(summary.forfeitedDeposits),
            summary.forfeitedCancelCount,
            Icons.gavel_outlined,
            AppTheme.statusCancelled,
          ),
        ),
      ],
    );
  }

  Widget _breakdownCard(
    String label,
    String amount,
    int count,
    IconData icon,
    Color color,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              amount,
              style: const TextStyle(
                color: AppTheme.textDark,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '$count rekod',
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpensesHeader() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Senarai Perbelanjaan',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),
          ),
        ),
        Text(
          '${_expenses.length} rekod',
          style: const TextStyle(
            color: AppTheme.textMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyExpensesCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Column(
          children: [
            const Icon(
              Icons.receipt_long_outlined,
              size: 38,
              color: AppTheme.textMuted,
            ),
            const SizedBox(height: 10),
            const Text(
              'Belum ada perbelanjaan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => _openExpenseForm(),
              child: const Text('Tambah Perbelanjaan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpenseCard(Expense expense) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openExpenseForm(existing: expense),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.statusCancelled.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.payments_outlined,
                  color: AppTheme.statusCancelled,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppFormatters.rm(expense.amount),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      expense.note.trim().isEmpty
                          ? AppFormatters.dateShort(expense.expenseDate)
                          : expense.note.trim(),
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13,
                      ),
                    ),
                    if (expense.note.trim().isNotEmpty)
                      Text(
                        AppFormatters.dateShort(expense.expenseDate),
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Kemaskini',
                onPressed: () => _openExpenseForm(existing: expense),
                icon: const Icon(Icons.edit_outlined, color: AppTheme.maroon),
              ),
              IconButton(
                tooltip: 'Padam',
                onPressed: () => _confirmDeleteExpense(expense),
                icon: const Icon(
                  Icons.delete_outline,
                  color: AppTheme.statusCancelled,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InitialBudgetDialog extends StatefulWidget {
  final double initialValue;

  const _InitialBudgetDialog({required this.initialValue});

  @override
  State<_InitialBudgetDialog> createState() => _InitialBudgetDialogState();
}

class _InitialBudgetDialogState extends State<_InitialBudgetDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialValue == widget.initialValue.roundToDouble()
          ? widget.initialValue.toStringAsFixed(0)
          : widget.initialValue.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Modal Awal'),
      content: TextField(
        controller: _controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Jumlah Modal (RM)',
          prefixText: 'RM ',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            final value =
                double.tryParse(_controller.text.trim().replaceAll(',', '.'));
            if (value == null || value < 0) return;
            Navigator.pop(context, value);
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _ExpenseFormSheet extends StatefulWidget {
  final Expense? existing;

  const _ExpenseFormSheet({this.existing});

  @override
  State<_ExpenseFormSheet> createState() => _ExpenseFormSheetState();
}

class _ExpenseFormSheetState extends State<_ExpenseFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  late DateTime _expenseDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final expense = widget.existing;
    _amountCtrl = TextEditingController(
      text: expense == null
          ? ''
          : (expense.amount == expense.amount.roundToDouble()
              ? expense.amount.toStringAsFixed(0)
              : expense.amount.toStringAsFixed(2)),
    );
    _noteCtrl = TextEditingController(text: expense?.note ?? '');
    _expenseDate = expense?.expenseDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _expenseDate = picked);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final amount =
        double.parse(_amountCtrl.text.trim().replaceAll(',', '.'));
    final note = _noteCtrl.text.trim();

    try {
      if (widget.existing == null) {
        await DatabaseService.instance.insertExpense(
          Expense(
            amount: amount,
            expenseDate: _expenseDate,
            note: note,
            createdAt: DateTime.now(),
          ),
        );
      } else {
        await DatabaseService.instance.updateExpense(
          widget.existing!.copyWith(
            amount: amount,
            expenseDate: _expenseDate,
            note: note,
          ),
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.existing == null
                    ? 'Tambah Perbelanjaan'
                    : 'Kemaskini Perbelanjaan',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Jumlah (RM)',
                  prefixText: 'RM ',
                ),
                validator: (value) {
                  final amount =
                      double.tryParse((value ?? '').replaceAll(',', '.'));
                  if (amount == null || amount <= 0) {
                    return 'Jumlah tidak sah';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nota (pilihan)',
                  hintText: 'Contoh: Bahan mentah',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  'Tarikh: ${AppFormatters.dateShort(_expenseDate)}',
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        widget.existing == null
                            ? 'Simpan Perbelanjaan'
                            : 'Kemaskini',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
