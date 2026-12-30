import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../services/prefs_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/business_profile_card.dart';


class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double _initialBudget = 0.0;
  bool _remindersEnabled = true;
  bool _isLoading = true;
  bool _isUpdatingReminder = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final budget = await PrefsService.instance.getInitialBudget();
    final reminders = await PrefsService.instance.getRemindersEnabled();
    if (!mounted) return;
    setState(() {
      _initialBudget = budget;
      _remindersEnabled = reminders;
      _isLoading = false;
    });
  }

  Future<void> _editInitialBudget() async {
    final updated = await showDialog<double>(
      context: context,
      builder: (_) => _SettingsBudgetDialog(initialValue: _initialBudget),
    );
    if (updated == null) return;

    await PrefsService.instance.setInitialBudget(updated);
    if (!mounted) return;
    setState(() => _initialBudget = updated);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Modal awal disimpan: ${AppFormatters.rm(updated)}.',
        ),
      ),
    );
  }

  Future<void> _toggleReminders(bool value) async {
    if (_isUpdatingReminder) return;
    setState(() {
      _isUpdatingReminder = true;
      _remindersEnabled = value;
    });

    try {
      await PrefsService.instance.setRemindersEnabled(value);

      if (value) {
        await NotificationService.instance.requestPermissions();
        final active = await DatabaseService.instance.getBookings(
          status: BookingStatus.processing,
        );
        await NotificationService.instance.rescheduleAllActive(active);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Peringatan 24 jam diaktifkan.'),
          ),
        );
      } else {
        await NotificationService.instance.cancelAllReminders();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Peringatan 24 jam dimatikan.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingReminder = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tetapan'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                const BusinessProfileCard(),
                const SizedBox(height: 14),
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.maroonTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.savings_outlined,
                        color: AppTheme.maroon,
                      ),
                    ),
                    title: const Text(
                      'Modal Awal Perniagaan',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        AppFormatters.rm(_initialBudget),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.maroon,
                        ),
                      ),
                    ),
                    trailing: const Icon(
                      Icons.edit_outlined,
                      color: AppTheme.maroon,
                    ),
                    onTap: _editInitialBudget,
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    secondary: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.maroonTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _remindersEnabled
                            ? Icons.notifications_active_outlined
                            : Icons.notifications_off_outlined,
                        color: AppTheme.maroon,
                      ),
                    ),
                    title: const Text(
                      'Peringatan Tempahan (24 Jam)',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                      ),
                    ),
                    subtitle: const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Text(
                        'Hantar notifikasi tepat 24 jam sebelum masa siap atau penghantaran.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ),
                    value: _remindersEnabled,
                    onChanged: _isUpdatingReminder ? null : _toggleReminders,
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: AppTheme.maroon,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Maklumat Aplikasi',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _infoRow('Versi', '1.0.0'),
                        const SizedBox(height: 6),
                        _infoRow('Mod Storan', 'Luar talian (Offline di telefon)'),
                        const SizedBox(height: 6),
                        _infoRow('Bahasa & Mata Wang', 'Bahasa Melayu (RM)'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.textDark,
          ),
        ),
      ],
    );
  }
}

class _SettingsBudgetDialog extends StatefulWidget {
  final double initialValue;

  const _SettingsBudgetDialog({required this.initialValue});

  @override
  State<_SettingsBudgetDialog> createState() => _SettingsBudgetDialogState();
}

class _SettingsBudgetDialogState extends State<_SettingsBudgetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    final val = widget.initialValue;
    _ctrl = TextEditingController(
      text: val == 0
          ? ''
          : (val == val.roundToDouble()
              ? val.toInt().toString()
              : val.toStringAsFixed(2)),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double? _parse(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return 0.0;
    return double.tryParse(cleaned);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Modal Awal Perniagaan'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Jumlah Modal Awal (RM)',
            prefixText: 'RM ',
            hintText: '1000',
          ),
          validator: (value) {
            final numVal = _parse(value ?? '');
            if (numVal == null || numVal < 0) {
              return 'Sila masukkan nilai yang sah.';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, _parse(_ctrl.text)!);
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
