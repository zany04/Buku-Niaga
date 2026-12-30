import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/menu_item.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../services/prefs_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class BookingFormScreen extends StatefulWidget {
  final Booking? existingBooking;

  const BookingFormScreen({super.key, this.existingBooking});

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _deliveryFeeCtrl;
  late final TextEditingController _depositCtrl;
  late final TextEditingController _notesCtrl;

  late FulfillmentType _fulfillmentType;
  late DateTime _dueDateTime;
  late List<BookingItem> _selectedItems;

  List<MenuItem> _menuItems = [];
  bool _remindersEnabled = true;
  bool _isSaving = false;

  bool get _isEditing => widget.existingBooking != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBooking;

    _nameCtrl = TextEditingController(text: existing?.customerName ?? '');
    _phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    _addressCtrl = TextEditingController(text: existing?.address ?? '');
    _deliveryFeeCtrl = TextEditingController(
      text: existing != null && existing.deliveryFee > 0
          ? _formatInputNumber(existing.deliveryFee)
          : '',
    );
    _depositCtrl = TextEditingController(
      text: existing != null && existing.deposit > 0
          ? _formatInputNumber(existing.deposit)
          : '',
    );
    _notesCtrl = TextEditingController(text: existing?.notes ?? '');

    _fulfillmentType = existing?.fulfillmentType ?? FulfillmentType.pickup;

    final defaultDue = DateTime.now().add(const Duration(days: 2));
    _dueDateTime = existing?.dueDateTime ??
        DateTime(defaultDue.year, defaultDue.month, defaultDue.day, 10, 0);

    _selectedItems =
        existing != null ? List<BookingItem>.from(existing.items) : [];

    _deliveryFeeCtrl.addListener(_onAmountChanged);
    _depositCtrl.addListener(_onAmountChanged);
    _loadSupportData();
  }

  Future<void> _loadSupportData() async {
    final menu = await DatabaseService.instance.getMenuItems();
    final remEnabled = await PrefsService.instance.getRemindersEnabled();
    if (!mounted) return;
    setState(() {
      _menuItems = menu;
      _remindersEnabled = remEnabled;
    });
  }

  void _onAmountChanged() {
    if (mounted) setState(() {});
  }

  String _formatInputNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  double _parseOptionalAmount(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return 0.0;
    return double.tryParse(cleaned) ?? -1.0;
  }

  double get _itemsTotal =>
      _selectedItems.fold(0.0, (sum, item) => sum + item.subtotal);

  double get _deliveryFee {
    if (_fulfillmentType != FulfillmentType.delivery) return 0.0;
    final val = _parseOptionalAmount(_deliveryFeeCtrl.text);
    return val > 0 ? val : 0.0;
  }

  double get _grandTotal => _itemsTotal + _deliveryFee;

  double get _deposit {
    final val = _parseOptionalAmount(_depositCtrl.text);
    return val > 0 ? val : 0.0;
  }

  double get _balanceDue {
    final diff = _grandTotal - _deposit;
    return diff < 0 ? 0.0 : diff;
  }

  @override
  void dispose() {
    _deliveryFeeCtrl.removeListener(_onAmountChanged);
    _depositCtrl.removeListener(_onAmountChanged);
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _deliveryFeeCtrl.dispose();
    _depositCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final minDate = DateTime(2020);
    final maxDate = DateTime(2100);
    final safeInitial = _dueDateTime.isBefore(minDate)
        ? minDate
        : _dueDateTime.isAfter(maxDate)
            ? maxDate
            : _dueDateTime;

    final picked = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: minDate,
      lastDate: maxDate,
      helpText: 'Pilih Tarikh Siap / Hantar',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked == null) return;

    setState(() {
      _dueDateTime = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _dueDateTime.hour,
        _dueDateTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueDateTime),
      helpText: 'Pilih Masa Siap / Hantar',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked == null) return;

    setState(() {
      _dueDateTime = DateTime(
        _dueDateTime.year,
        _dueDateTime.month,
        _dueDateTime.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _addItemFromMenu() async {
    if (_menuItems.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Menu Masih Kosong'),
          content: const Text(
            'Sila tambah sekurang-kurangnya satu hidangan di tab Menu dahulu sebelum memasukkan item tempahan.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Faham'),
            ),
          ],
        ),
      );
      return;
    }

    final chosenMenu = await showModalBottomSheet<MenuItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _MenuPickerSheet(menuItems: _menuItems),
    );

    if (chosenMenu == null || !mounted) return;

    final addedItem = await showModalBottomSheet<BookingItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ItemQuantitySheet(menuItem: chosenMenu),
    );

    if (addedItem != null && mounted) {
      setState(() => _selectedItems.add(addedItem));
    }
  }

  Future<void> _editSelectedItem(int index) async {
    final current = _selectedItems[index];
    final updated = await showModalBottomSheet<BookingItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ItemQuantitySheet(existingItem: current),
    );

    if (updated != null && mounted) {
      setState(() => _selectedItems[index] = updated);
    }
  }

  Future<void> _saveBooking() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sila tambah sekurang-kurangnya satu item menu.'),
        ),
      );
      return;
    }

    final deliveryVal = _fulfillmentType == FulfillmentType.delivery
        ? _parseOptionalAmount(_deliveryFeeCtrl.text)
        : 0.0;
    if (deliveryVal < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Caj penghantaran tidak sah.')),
      );
      return;
    }

    final depositVal = _parseOptionalAmount(_depositCtrl.text);
    if (depositVal < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jumlah deposit tidak sah.')),
      );
      return;
    }

    final grandTotal = _itemsTotal + deliveryVal;
    if (depositVal > grandTotal + 0.001) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Deposit tidak boleh melebihi jumlah keseluruhan.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final existing = widget.existingBooking;
      final booking = Booking(
        id: existing?.id,
        customerName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        fulfillmentType: _fulfillmentType,
        deliveryFee: deliveryVal,
        dueDateTime: _dueDateTime,
        deposit: depositVal,
        status: existing?.status ?? BookingStatus.processing,
        depositAction: existing?.depositAction ?? DepositAction.none,
        createdAt: existing?.createdAt ?? DateTime.now(),
        completedAt: existing?.completedAt,
        cancelledAt: existing?.cancelledAt,
        items: _selectedItems,
      );

      if (existing == null) {
        final newId = await DatabaseService.instance.insertBooking(booking);
        await NotificationService.instance.scheduleBookingReminder(
          booking.copyWith(id: newId),
        );
      } else {
        await DatabaseService.instance.updateBooking(booking);
        if (booking.status == BookingStatus.processing) {
          await NotificationService.instance.scheduleBookingReminder(booking);
        } else if (booking.id != null) {
          await NotificationService.instance.cancelBookingReminder(booking.id!);
        }
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildReminderNote() {
    final existing = widget.existingBooking;
    if (existing != null && existing.status != BookingStatus.processing) {
      return const SizedBox.shrink();
    }

    final reminderTime =
        _dueDateTime.subtract(const Duration(hours: 24));
    final String text;
    final IconData icon;
    final Color color;

    if (!_remindersEnabled) {
      text = 'Peringatan 24 jam sedang dimatikan di Tetapan.';
      icon = Icons.notifications_off_outlined;
      color = AppTheme.textMuted;
    } else if (reminderTime.isAfter(DateTime.now())) {
      text = 'Notifikasi peringatan: ${AppFormatters.dateTime(reminderTime)}';
      icon = Icons.notifications_active_outlined;
      color = AppTheme.statusCompleted;
    } else {
      text =
          'Kurang dari 24 jam lagi — notifikasi peringatan tidak dijadualkan.';
      icon = Icons.info_outline;
      color = AppTheme.statusProcessing;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final depositExceeds = _deposit > _grandTotal + 0.001;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Kemaskini Tempahan' : 'Tempahan Baru'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
          children: [
            _buildSectionCard(
              title: 'Maklumat Pelanggan',
              icon: Icons.person_outline,
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama Pelanggan *',
                      hintText: 'Contoh: Puan Aminah',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Sila masukkan nama pelanggan.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. Telefon',
                      hintText: 'Contoh: 012-3456789',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Alamat',
                      hintText: 'Masukkan alamat jika penghantaran',
                      prefixIcon: Icon(Icons.location_on_outlined),
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _buildSectionCard(
              title: 'Kaedah & Masa',
              icon: Icons.schedule_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<FulfillmentType>(
                    segments: FulfillmentType.values
                        .map(
                          (type) => ButtonSegment<FulfillmentType>(
                            value: type,
                            icon: Icon(
                              type == FulfillmentType.pickup
                                  ? Icons.storefront_outlined
                                  : Icons.delivery_dining_outlined,
                            ),
                            label: Text(type.label),
                          ),
                        )
                        .toList(),
                    selected: {_fulfillmentType},
                    onSelectionChanged: (selection) {
                      setState(() => _fulfillmentType = selection.first);
                    },
                  ),
                  if (_fulfillmentType == FulfillmentType.delivery) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _deliveryFeeCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Caj Penghantaran (RM)',
                        hintText: 'Contoh: 5.00',
                        prefixText: 'RM ',
                        prefixIcon: Icon(Icons.local_shipping_outlined),
                      ),
                      validator: (value) {
                        if (_fulfillmentType != FulfillmentType.delivery) {
                          return null;
                        }
                        if (_parseOptionalAmount(value ?? '') < 0) {
                          return 'Caj penghantaran tidak sah.';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _PickerTile(
                          icon: Icons.calendar_today_outlined,
                          label: 'Tarikh Siap / Hantar',
                          value: AppFormatters.dateShort(_dueDateTime),
                          onTap: _pickDate,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PickerTile(
                          icon: Icons.access_time_outlined,
                          label: 'Masa',
                          value: AppFormatters.time(_dueDateTime),
                          onTap: _pickTime,
                        ),
                      ),
                    ],
                  ),
                  _buildReminderNote(),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _buildSectionCard(
              title: 'Item Tempahan',
              icon: Icons.shopping_bag_outlined,
              trailing: TextButton.icon(
                onPressed: _addItemFromMenu,
                icon: const Icon(Icons.add_circle_outline, size: 20),
                label: const Text('Tambah Item'),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_selectedItems.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.cream,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: const Text(
                        'Belum ada item dipilih. Tekan "Tambah Item" untuk pilih dari senarai Menu.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                    )
                  else
                    ..._selectedItems.asMap().entries.map((entry) {
                      final index = entry.key;
                      final item = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.cream,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.itemName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: AppTheme.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${AppFormatters.qty(item.orderedQty)} ${item.unit.label} '
                                    '(${AppFormatters.rm(item.unitPrice)} / '
                                    '${AppFormatters.qty(item.baseQty)} ${item.unit.label})',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              AppFormatters.rm(item.subtotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                                color: AppTheme.maroon,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Ubah kuantiti',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 20,
                                color: AppTheme.maroon,
                              ),
                              onPressed: () => _editSelectedItem(index),
                            ),
                            IconButton(
                              tooltip: 'Buang',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.close,
                                size: 20,
                                color: AppTheme.statusCancelled,
                              ),
                              onPressed: () {
                                setState(() => _selectedItems.removeAt(index));
                              },
                            ),
                          ],
                        ),
                      );
                    }),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _addItemFromMenu,
                    icon: const Icon(Icons.add),
                    label: Text(
                      _selectedItems.isEmpty
                          ? 'Pilih Item dari Menu'
                          : 'Tambah Lagi Item',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _buildSectionCard(
              title: 'Bayaran & Deposit',
              icon: Icons.payments_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SummaryRow(
                    label: 'Jumlah Makanan',
                    value: AppFormatters.rm(_itemsTotal),
                  ),
                  if (_fulfillmentType == FulfillmentType.delivery) ...[
                    const SizedBox(height: 6),
                    _SummaryRow(
                      label: 'Caj Penghantaran',
                      value: AppFormatters.rm(_deliveryFee),
                    ),
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                  _SummaryRow(
                    label: 'Jumlah Keseluruhan',
                    value: AppFormatters.rm(_grandTotal),
                    isBold: true,
                    valueColor: AppTheme.maroon,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _depositCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Deposit Diterima (RM) — Pilihan',
                      hintText: 'Biarkan kosong jika tiada deposit',
                      prefixText: 'RM ',
                      prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                    ),
                    validator: (value) {
                      final dep = _parseOptionalAmount(value ?? '');
                      if (dep < 0) return 'Jumlah deposit tidak sah.';
                      if (dep > _grandTotal + 0.001) {
                        return 'Deposit tidak boleh melebihi jumlah keseluruhan.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: depositExceeds
                          ? AppTheme.statusCancelled.withValues(alpha: 0.1)
                          : (_balanceDue == 0 && _grandTotal > 0 && _deposit > 0)
                              ? AppTheme.statusCompleted.withValues(alpha: 0.1)
                              : AppTheme.maroonTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          depositExceeds
                              ? 'Semak Semula Deposit'
                              : (_balanceDue == 0 &&
                                      _grandTotal > 0 &&
                                      _deposit > 0)
                                  ? 'Status Bayaran'
                                  : 'Baki Perlu Dibayar',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textDark,
                          ),
                        ),
                        Text(
                          depositExceeds
                              ? 'Melebihi Jumlah'
                              : (_balanceDue == 0 &&
                                      _grandTotal > 0 &&
                                      _deposit > 0)
                                  ? 'Bayar Penuh'
                                  : AppFormatters.rm(_balanceDue),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: depositExceeds
                                ? AppTheme.statusCancelled
                                : (_balanceDue == 0 &&
                                        _grandTotal > 0 &&
                                        _deposit > 0)
                                    ? AppTheme.statusCompleted
                                    : AppTheme.maroon,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _buildSectionCard(
              title: 'Nota Tambahan',
              icon: Icons.note_alt_outlined,
              child: TextFormField(
                controller: _notesCtrl,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText:
                      'Permintaan khas pelanggan (cth: kurang pedas, asingkan sambal)',
                ),
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: _isSaving ? null : _saveBooking,
              icon: const Icon(Icons.save_outlined),
              label: Text(
                _isSaving
                    ? 'Menyimpan...'
                    : (_isEditing ? 'Simpan Perubahan' : 'Simpan Tempahan'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
    Widget? trailing,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: AppTheme.maroon, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.cream,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.maroon, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 15.5 : 14,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            color: AppTheme.textDark,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 17 : 14.5,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ?? AppTheme.textDark,
          ),
        ),
      ],
    );
  }
}

class _MenuPickerSheet extends StatelessWidget {
  final List<MenuItem> menuItems;

  const _MenuPickerSheet({required this.menuItems});

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.65;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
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
              const SizedBox(height: 14),
              const Text(
                'Pilih Menu',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: menuItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = menuItems[index];
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppTheme.border),
                      ),
                      tileColor: AppTheme.cream,
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.maroonTint,
                        child: Text(
                          item.unit.label.toUpperCase(),
                          style: const TextStyle(
                            color: AppTheme.maroon,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: Text(
                        item.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textDark,
                        ),
                      ),
                      subtitle: Text(
                        item.priceSummary,
                        style: const TextStyle(
                          color: AppTheme.maroon,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: AppTheme.maroon,
                      ),
                      onTap: () => Navigator.pop(context, item),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemQuantitySheet extends StatefulWidget {
  final MenuItem? menuItem;
  final BookingItem? existingItem;

  const _ItemQuantitySheet({
    this.menuItem,
    this.existingItem,
  }) : assert(menuItem != null || existingItem != null);

  @override
  State<_ItemQuantitySheet> createState() => _ItemQuantitySheetState();
}

class _ItemQuantitySheetState extends State<_ItemQuantitySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _qtyCtrl;

  String get _name =>
      widget.existingItem?.itemName ?? widget.menuItem!.name;
  PriceUnit get _unit =>
      widget.existingItem?.unit ?? widget.menuItem!.unit;
  double get _baseQty =>
      widget.existingItem?.baseQty ?? widget.menuItem!.baseQty;
  double get _unitPrice =>
      widget.existingItem?.unitPrice ?? widget.menuItem!.price;

  @override
  void initState() {
    super.initState();
    final initialQty = widget.existingItem != null
        ? widget.existingItem!.orderedQty
        : _baseQty;
    _qtyCtrl = TextEditingController(text: AppFormatters.qty(initialQty));
    _qtyCtrl.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  double? _parseQty(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  double _calculateSubtotal(double qty) {
    if (_baseQty <= 0 || qty <= 0) return 0;
    return (qty / _baseQty) * _unitPrice;
  }

  List<String> get _quickQuantities {
    switch (_unit) {
      case PriceUnit.pack:
        return ['1', '2', '3', '5', '10'];
      case PriceUnit.kg:
        return ['0.5', '1', '1.5', '2', '3'];
      case PriceUnit.g:
        return ['100', '250', '500', '750', '1000'];
    }
  }

  @override
  void dispose() {
    _qtyCtrl.removeListener(_onChanged);
    _qtyCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;
    final qty = _parseQty(_qtyCtrl.text)!;
    final subtotal = _calculateSubtotal(qty);

    final result = widget.existingItem != null
        ? widget.existingItem!.copyWith(
            orderedQty: qty,
            subtotal: subtotal,
          )
        : BookingItem(
            menuItemId: widget.menuItem!.id,
            itemName: _name,
            unit: _unit,
            baseQty: _baseQty,
            unitPrice: _unitPrice,
            orderedQty: qty,
            subtotal: subtotal,
          );

    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final parsedQty = _parseQty(_qtyCtrl.text) ?? 0;
    final subtotal = _calculateSubtotal(parsedQty);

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
                _name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Harga rujukan: ${AppFormatters.rm(_unitPrice)} setiap '
                '${AppFormatters.qty(_baseQty)} ${_unit.label}',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.maroon,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _qtyCtrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Kuantiti Ditempah (${_unit.label})',
                  suffixText: _unit.label,
                ),
                validator: (value) {
                  final qty = _parseQty(value ?? '');
                  if (qty == null || qty <= 0) {
                    return 'Sila masukkan kuantiti yang sah.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _quickQuantities.map((preset) {
                  final selected = _qtyCtrl.text.trim() == preset;
                  return ChoiceChip(
                    label: Text('$preset ${_unit.label}'),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _qtyCtrl.text = preset);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.cream,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Subtotal Item',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textDark,
                      ),
                    ),
                    Text(
                      AppFormatters.rm(subtotal),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.maroon,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: _confirm,
                      icon: const Icon(Icons.check),
                      label: Text(
                        widget.existingItem == null
                            ? 'Masukkan Item'
                            : 'Simpan Kuantiti',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
