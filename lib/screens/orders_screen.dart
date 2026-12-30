import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_logo.dart';
import 'booking_form_screen.dart';
import '../services/business_profile_service.dart';


class OrdersScreen extends StatefulWidget {
  final VoidCallback? onOpenSettings;
  final VoidCallback? onDataChanged;

  const OrdersScreen({
    super.key,
    this.onOpenSettings,
    this.onDataChanged,
  });

  @override
  State<OrdersScreen> createState() => OrdersScreenState();
}

class OrdersScreenState extends State<OrdersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  List<Booking> _activeBookings = [];
  List<Booking> _completedBookings = [];
  List<Booking> _cancelledBookings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    reload();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> reload() async {
    final results = await Future.wait([
      DatabaseService.instance.getBookings(status: BookingStatus.processing),
      DatabaseService.instance.getBookings(status: BookingStatus.completed),
      DatabaseService.instance.getBookings(status: BookingStatus.cancelled),
    ]);

    if (!mounted) return;
    setState(() {
      _activeBookings = results[0];
      _completedBookings = results[1];
      _cancelledBookings = results[2];
      _isLoading = false;
    });
  }

  int get _dueTomorrowCount {
    final now = DateTime.now();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);
    return _activeBookings.where((b) {
      final dueUtc = DateTime.utc(
        b.dueDateTime.year,
        b.dueDateTime.month,
        b.dueDateTime.day,
      );
      return dueUtc.difference(todayUtc).inDays == 1;
    }).length;
  }

  Future<void> _openBookingForm({Booking? existing}) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => BookingFormScreen(existingBooking: existing),
      ),
    );

    if (saved == true) {
      await reload();
      widget.onDataChanged?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Tempahan baru berjaya disimpan.'
                : 'Tempahan berjaya dikemas kini.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmComplete(Booking booking) async {
    final id = booking.id;
    if (id == null) return;

    final balanceNote = booking.balanceDue > 0
        ? '\n\nBaki perlu diterima: ${AppFormatters.rm(booking.balanceDue)}'
        : '\n\nBayaran penuh telah diterima.';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tandakan Selesai?'),
        content: Text(
          'Tempahan atas nama "${booking.customerName}" bernilai '
          '${AppFormatters.rm(booking.grandTotal)} akan dipindahkan ke rekod Selesai '
          'dan dikira sebagai Hasil Jualan.$balanceNote',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.statusCompleted,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Selesai'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await DatabaseService.instance.updateBookingStatus(
      id: id,
      status: BookingStatus.completed,
    );
    await NotificationService.instance.cancelBookingReminder(id);
    await reload();
    widget.onDataChanged?.call();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Tempahan "${booking.customerName}" selesai & masuk Hasil Jualan.',
        ),
      ),
    );
  }

  Future<void> _confirmCancel(Booking booking) async {
    final id = booking.id;
    if (id == null) return;

    DepositAction? chosenAction;

    if (booking.deposit > 0) {
      chosenAction = await showDialog<DepositAction>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Batalkan Tempahan?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tempahan "${booking.customerName}" mempunyai deposit sebanyak '
                '${AppFormatters.rm(booking.deposit)}. Pilih tindakan untuk deposit ini:',
                style: const TextStyle(height: 1.4),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.textDark,
                  side: const BorderSide(color: AppTheme.border, width: 1.4),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                onPressed: () => Navigator.pop(ctx, DepositAction.refunded),
                icon: const Icon(
                  Icons.reply_rounded,
                  color: AppTheme.maroon,
                ),
                label: const Text('Dipulangkan (RM 0 dikira jualan)'),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.statusCancelled,
                  foregroundColor: Colors.white,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                onPressed: () => Navigator.pop(ctx, DepositAction.forfeited),
                icon: const Icon(Icons.savings_outlined),
                label: Text(
                  'Hangus (${AppFormatters.rm(booking.deposit)} masuk jualan)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } else {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Batalkan Tempahan?'),
          content: Text(
            'Tempahan "${booking.customerName}" akan dibatalkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Tutup'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.statusCancelled,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ya, Batalkan'),
            ),
          ],
        ),
      );
      if (confirm == true) chosenAction = DepositAction.none;
    }

    if (chosenAction == null) return;

    await DatabaseService.instance.updateBookingStatus(
      id: id,
      status: BookingStatus.cancelled,
      depositAction: chosenAction,
    );
    await NotificationService.instance.cancelBookingReminder(id);
    await reload();
    widget.onDataChanged?.call();

    if (!mounted) return;
    final msg = chosenAction == DepositAction.forfeited
        ? 'Tempahan dibatalkan. Deposit hangus dimasukkan ke Hasil Jualan.'
        : chosenAction == DepositAction.refunded
            ? 'Tempahan dibatalkan. Deposit ditanda sebagai dipulangkan.'
            : 'Tempahan "${booking.customerName}" telah dibatalkan.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _confirmRestore(Booking booking) async {
    final id = booking.id;
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kembalikan ke Aktif?'),
        content: Text(
          'Tempahan "${booking.customerName}" akan dikembalikan kepada status '
          'Sedang Diproses dan pengiraan Kewangan akan dikemas kini semula.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Pulihkan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await DatabaseService.instance.updateBookingStatus(
      id: id,
      status: BookingStatus.processing,
      depositAction: DepositAction.none,
    );
    await NotificationService.instance.scheduleBookingReminder(
      booking.copyWith(
        status: BookingStatus.processing,
        depositAction: DepositAction.none,
        clearCompletedAt: true,
        clearCancelledAt: true,
      ),
    );
    await reload();
    widget.onDataChanged?.call();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Tempahan "${booking.customerName}" dikembalikan ke Aktif.',
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Booking booking) async {
    final id = booking.id;
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Padam Rekod Kekal?'),
        content: Text(
          'Anda pasti mahu memadam rekod "${booking.customerName}" secara kekal?\n\n'
          'Rekod ini tidak boleh dikembalikan dan akan memberi kesan kepada jumlah Kewangan.',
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

    await NotificationService.instance.cancelBookingReminder(id);
    await DatabaseService.instance.deleteBooking(id);
    await reload();
    widget.onDataChanged?.call();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Rekod "${booking.customerName}" telah dipadam.'),
      ),
    );
  }

  void _showBookingDetails(Booking booking) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final maxHeight = MediaQuery.of(sheetCtx).size.height * 0.85;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              booking.customerName,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textDark,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              AppFormatters.dateFull(booking.dueDateTime),
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppTheme.textMuted,
                              ),
                            ),
                            Text(
                              'Masa: ${AppFormatters.time(booking.dueDateTime)}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.maroon,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _StatusChip(status: booking.status),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.cream,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _DetailInfoRow(
                          icon: booking.fulfillmentType ==
                                  FulfillmentType.delivery
                              ? Icons.delivery_dining_outlined
                              : Icons.storefront_outlined,
                          text: booking.fulfillmentType.label,
                        ),
                        if (booking.phone.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _DetailInfoRow(
                            icon: Icons.phone_outlined,
                            text: booking.phone,
                          ),
                        ],
                        if (booking.address.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _DetailInfoRow(
                            icon: Icons.location_on_outlined,
                            text: booking.address,
                          ),
                        ],
                        if (booking.notes.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _DetailInfoRow(
                            icon: Icons.note_alt_outlined,
                            text: 'Nota: ${booking.notes}',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Senarai Item',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...booking.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.itemName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textDark,
                                  ),
                                ),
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
                              color: AppTheme.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                  _MoneyLine(
                    label: 'Jumlah Makanan',
                    value: AppFormatters.rm(booking.itemsTotal),
                  ),
                  if (booking.fulfillmentType == FulfillmentType.delivery) ...[
                    const SizedBox(height: 6),
                    _MoneyLine(
                      label: 'Caj Penghantaran',
                      value: AppFormatters.rm(booking.deliveryFee),
                    ),
                  ],
                  const SizedBox(height: 6),
                  _MoneyLine(
                    label: 'Jumlah Keseluruhan',
                    value: AppFormatters.rm(booking.grandTotal),
                    isBold: true,
                    color: AppTheme.maroon,
                  ),
                  if (booking.deposit > 0) ...[
                    const SizedBox(height: 6),
                    _MoneyLine(
                      label: 'Deposit Diterima',
                      value: AppFormatters.rm(booking.deposit),
                      color: AppTheme.statusCompleted,
                    ),
                  ],
                  if (booking.status == BookingStatus.processing) ...[
                    const SizedBox(height: 6),
                    _MoneyLine(
                      label: 'Baki Perlu Dibayar',
                      value: booking.balanceDue == 0 && booking.grandTotal > 0
                          ? 'Bayar Penuh'
                          : AppFormatters.rm(booking.balanceDue),
                      isBold: true,
                      color: booking.balanceDue == 0
                          ? AppTheme.statusCompleted
                          : AppTheme.statusProcessing,
                    ),
                  ],
                  if (booking.status == BookingStatus.cancelled &&
                      booking.deposit > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: booking.isForfeitedDeposit
                            ? AppTheme.statusCompleted.withValues(alpha: 0.1)
                            : AppTheme.creamDark,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        booking.isForfeitedDeposit
                            ? 'Deposit ${AppFormatters.rm(booking.deposit)} — Hangus (dikira dalam Hasil Jualan).'
                            : 'Deposit ${AppFormatters.rm(booking.deposit)} — Dipulangkan (RM 0 dikira jualan).',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: booking.isForfeitedDeposit
                              ? AppTheme.statusCompleted
                              : AppTheme.textDark,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    'Direkod pada: ${AppFormatters.dateTime(booking.createdAt)}'
                    '${booking.completedAt != null ? '\nDiselesaikan: ${AppFormatters.dateTime(booking.completedAt!)}' : ''}'
                    '${booking.cancelledAt != null ? '\nDibatalkan: ${AppFormatters.dateTime(booking.cancelledAt!)}' : ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (booking.status == BookingStatus.processing) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(sheetCtx);
                              _openBookingForm(existing: booking);
                            },
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Kemaskini'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.statusCompleted,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              Navigator.pop(sheetCtx);
                              _confirmComplete(booking);
                            },
                            icon: const Icon(Icons.check_circle_outline),
                            label: const Text('Selesai'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.statusCancelled,
                              side: const BorderSide(
                                color: AppTheme.statusCancelled,
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(sheetCtx);
                              _confirmCancel(booking);
                            },
                            icon: const Icon(Icons.cancel_outlined),
                            label: const Text('Batalkan Tempahan'),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(sheetCtx);
                              _confirmRestore(booking);
                            },
                            icon: const Icon(Icons.restore_rounded),
                            label: const Text('Pulihkan'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.statusCancelled,
                              side: const BorderSide(
                                color: AppTheme.statusCancelled,
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(sheetCtx);
                              _confirmDelete(booking);
                            },
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Padam Rekod'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const AppLogo(size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: ValueListenableBuilder<BusinessProfile>(
                valueListenable: BusinessProfileService.instance.notifier,
                builder: (_, profile, _) => Text(
                  profile.displayName,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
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
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.gold,
          indicatorWeight: 3,
          labelColor: AppTheme.cream,
          unselectedLabelColor: AppTheme.cream.withValues(alpha: 0.72),
          labelStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
          tabs: [
            Tab(text: 'Aktif (${_activeBookings.length})'),
            Tab(text: 'Selesai (${_completedBookings.length})'),
            Tab(text: 'Batal (${_cancelledBookings.length})'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildDashboardStrip(),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildBookingList(
                        bookings: _activeBookings,
                        emptyIcon: Icons.assignment_outlined,
                        emptyTitle: 'Tiada tempahan aktif',
                        emptySubtitle:
                            'Tekan "+ Tempahan Baru" untuk rekod tempahan pelanggan.',
                        showAddButton: true,
                      ),
                      _buildBookingList(
                        bookings: _completedBookings,
                        emptyIcon: Icons.task_alt_outlined,
                        emptyTitle: 'Belum ada rekod selesai',
                        emptySubtitle:
                            'Tempahan yang ditanda Selesai akan disimpan kekal di sini.',
                      ),
                      _buildBookingList(
                        bookings: _cancelledBookings,
                        emptyIcon: Icons.event_busy_outlined,
                        emptyTitle: 'Tiada tempahan dibatalkan',
                        emptySubtitle:
                            'Semua tempahan yang dibatalkan akan direkodkan di sini.',
                      ),
                    ],
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_booking_fab',
        onPressed: () => _openBookingForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tempahan Baru'),
      ),
    );
  }

  Widget _buildDashboardStrip() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      color: AppTheme.cream,
      child: Row(
        children: [
          Expanded(
            child: _StatCard(
              label: 'Perlu Disiapkan',
              count: _activeBookings.length,
              color: AppTheme.statusProcessing,
              icon: Icons.pending_actions_outlined,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatCard(
              label: 'Esok',
              count: _dueTomorrowCount,
              color: AppTheme.maroon,
              icon: Icons.notifications_active_outlined,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatCard(
              label: 'Selesai',
              count: _completedBookings.length,
              color: AppTheme.statusCompleted,
              icon: Icons.check_circle_outline,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingList({
    required List<Booking> bookings,
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptySubtitle,
    bool showAddButton = false,
  }) {
    if (bookings.isEmpty) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(28, 56, 28, 100),
          children: [
            Column(
              children: [
                Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    color: AppTheme.creamDark,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Icon(emptyIcon, size: 36, color: AppTheme.maroon),
                ),
                const SizedBox(height: 14),
                Text(
                  emptyTitle,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  emptySubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textMuted,
                  ),
                ),
                if (showAddButton) ...[
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () => _openBookingForm(),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah Tempahan'),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: reload,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
        itemCount: bookings.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) => _buildBookingCard(bookings[index]),
      ),
    );
  }

  Widget _buildUrgencyBadge(Booking booking) {
    if (booking.status != BookingStatus.processing) {
      return const SizedBox.shrink();
    }

    final now = DateTime.now();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);
    final dueUtc = DateTime.utc(
      booking.dueDateTime.year,
      booking.dueDateTime.month,
      booking.dueDateTime.day,
    );
    final dayDiff = dueUtc.difference(todayUtc).inDays;

    String? label;
    Color? color;
    if (booking.dueDateTime.isBefore(now)) {
      label = 'Lewat';
      color = AppTheme.statusCancelled;
    } else if (dayDiff == 0) {
      label = 'Hari Ini';
      color = AppTheme.statusProcessing;
    } else if (dayDiff == 1) {
      label = 'Esok';
      color = AppTheme.gold;
    }

    if (label == null || color == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color == AppTheme.gold ? AppTheme.maroonDark : color,
        ),
      ),
    );
  }

  Widget _buildBookingCard(Booking booking) {
    final itemsPreview = booking.items.isEmpty
        ? 'Tiada item'
        : booking.items
            .map((i) => '${i.itemName} (${AppFormatters.qty(i.orderedQty)} ${i.unit.label})')
            .join(', ');

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showBookingDetails(booking),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking.customerName,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule,
                              size: 14,
                              color: AppTheme.maroon,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                AppFormatters.dateTime(booking.dueDateTime),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.maroon,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _buildUrgencyBadge(booking),
                      if (booking.status == BookingStatus.processing)
                        const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.creamDark,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          booking.fulfillmentType.label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                itemsPreview,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.textMuted,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.cream,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.border, width: 0.8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Jumlah',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        Text(
                          AppFormatters.rm(booking.grandTotal),
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textDark,
                          ),
                        ),
                      ],
                    ),
                    if (booking.status == BookingStatus.processing)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            booking.deposit > 0
                                ? 'Deposit: ${AppFormatters.rm(booking.deposit)}'
                                : 'Tiada Deposit',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          Text(
                            booking.balanceDue == 0 && booking.grandTotal > 0
                                ? 'Bayar Penuh'
                                : 'Baki: ${AppFormatters.rm(booking.balanceDue)}',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: booking.balanceDue == 0
                                  ? AppTheme.statusCompleted
                                  : AppTheme.maroon,
                            ),
                          ),
                        ],
                      )
                    else if (booking.status == BookingStatus.completed)
                      const _StatusChip(status: BookingStatus.completed)
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const _StatusChip(status: BookingStatus.cancelled),
                          if (booking.deposit > 0) ...[
                            const SizedBox(height: 3),
                            Text(
                              booking.isForfeitedDeposit
                                  ? 'Deposit hangus: ${AppFormatters.rm(booking.deposit)}'
                                  : 'Deposit dipulangkan',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: booking.isForfeitedDeposit
                                    ? AppTheme.statusCompleted
                                    : AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
              if (booking.status == BookingStatus.processing) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          foregroundColor: AppTheme.statusCancelled,
                          side: const BorderSide(
                            color: AppTheme.statusCancelled,
                            width: 1.1,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () => _confirmCancel(booking),
                        icon: const Icon(Icons.close, size: 18),
                        label: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          backgroundColor: AppTheme.statusCompleted,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () => _confirmComplete(booking),
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Tandakan Selesai'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const Spacer(),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final BookingStatus status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final Color color;
    switch (status) {
      case BookingStatus.processing:
        color = AppTheme.statusProcessing;
      case BookingStatus.completed:
        color = AppTheme.statusCompleted;
      case BookingStatus.cancelled:
        color = AppTheme.statusCancelled;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _DetailInfoRow({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppTheme.maroon),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.textDark,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

class _MoneyLine extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? color;

  const _MoneyLine({
    required this.label,
    required this.value,
    this.isBold = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isBold ? 15 : 13.5,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            color: AppTheme.textDark,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 16 : 14,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: color ?? AppTheme.textDark,
          ),
        ),
      ],
    );
  }
}
