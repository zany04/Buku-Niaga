import 'package:flutter/material.dart';

import '../models/menu_item.dart';
import '../services/database_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_logo.dart';

class MenuScreen extends StatefulWidget {
  final VoidCallback? onOpenSettings;
  final VoidCallback? onDataChanged;

  const MenuScreen({
    super.key,
    this.onOpenSettings,
    this.onDataChanged,
  });

  @override
  State<MenuScreen> createState() => MenuScreenState();
}

class MenuScreenState extends State<MenuScreen> {
  List<MenuItem> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    final items = await DatabaseService.instance.getMenuItems();
    if (!mounted) return;
    setState(() {
      _items = items;
      _isLoading = false;
    });
  }

  Future<void> _openForm({MenuItem? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _MenuFormSheet(existing: existing),
    );

    if (saved == true) {
      await reload();
      widget.onDataChanged?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Menu berjaya ditambah.'
                : 'Menu berjaya dikemas kini.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDelete(MenuItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Padam Menu?'),
        content: Text(
          'Anda pasti mahu memadam "${item.name}"?\n\n'
          'Nota: Tempahan sedia ada yang menggunakan menu ini tidak akan berubah.',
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

    if (confirmed == true && item.id != null) {
      await DatabaseService.instance.deleteMenuItem(item.id!);
      await reload();
      widget.onDataChanged?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${item.name}" telah dipadam.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: [
            AppLogo(size: 36),
            SizedBox(width: 12),
            Text('Senarai Menu'),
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: reload,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    itemCount: _items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _buildHeaderCard();
                      }
                      final item = _items[index - 1];
                      return Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: _buildMenuCard(item),
                      );
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_menu_fab',
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Menu'),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.creamDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.restaurant_menu, color: AppTheme.maroon, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Jumlah Menu: ${_items.length} item',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.textDark,
                fontSize: 15,
              ),
            ),
          ),
          const Text(
            'Harga fleksibel',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard(MenuItem item) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openForm(existing: item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppTheme.maroonTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  item.unit.label.toUpperCase(),
                  style: const TextStyle(
                    color: AppTheme.maroon,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${AppFormatters.rm(item.price)} setiap '
                      '${AppFormatters.qty(item.baseQty)}${item.unit.label}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.maroon,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Kemaskini',
                icon: const Icon(Icons.edit_outlined, color: AppTheme.maroon),
                onPressed: () => _openForm(existing: item),
              ),
              IconButton(
                tooltip: 'Padam',
                icon: const Icon(
                  Icons.delete_outline,
                  color: AppTheme.statusCancelled,
                ),
                onPressed: () => _confirmDelete(item),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: AppTheme.creamDark,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.border),
              ),
              child: const Icon(
                Icons.restaurant_menu_outlined,
                size: 38,
                color: AppTheme.maroon,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Belum ada menu lagi',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tambah produk atau menu perniagaan anda bersama harga per pek, kg, atau gram.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Menu Pertama'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuFormSheet extends StatefulWidget {
  final MenuItem? existing;

  const _MenuFormSheet({this.existing});

  @override
  State<_MenuFormSheet> createState() => _MenuFormSheetState();
}

class _MenuFormSheetState extends State<_MenuFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _baseQtyCtrl;
  late PriceUnit _unit;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    _nameCtrl = TextEditingController(text: item?.name ?? '');
    _priceCtrl = TextEditingController(
      text: item != null ? _formatInputNumber(item.price) : '',
    );
    _baseQtyCtrl = TextEditingController(
      text: item != null ? AppFormatters.qty(item.baseQty) : '1',
    );
    _unit = item?.unit ?? PriceUnit.pack;

    _priceCtrl.addListener(_onPreviewChanged);
    _baseQtyCtrl.addListener(_onPreviewChanged);
  }

  void _onPreviewChanged() {
    if (mounted) setState(() {});
  }

  String _formatInputNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  double? _parseNumber(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  @override
  void dispose() {
    _priceCtrl.removeListener(_onPreviewChanged);
    _baseQtyCtrl.removeListener(_onPreviewChanged);
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _baseQtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final price = _parseNumber(_priceCtrl.text)!;
    final baseQty = _parseNumber(_baseQtyCtrl.text)!;
    final name = _nameCtrl.text.trim();

    setState(() => _isSaving = true);
    try {
      if (widget.existing == null) {
        await DatabaseService.instance.insertMenuItem(
          MenuItem(
            name: name,
            price: price,
            baseQty: baseQty,
            unit: _unit,
          ),
        );
      } else {
        await DatabaseService.instance.updateMenuItem(
          widget.existing!.copyWith(
            name: name,
            price: price,
            baseQty: baseQty,
            unit: _unit,
          ),
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  List<String> get _quickBaseQtySuggestions {
    switch (_unit) {
      case PriceUnit.pack:
        return ['1', '2', '5', '10'];
      case PriceUnit.kg:
        return ['0.5', '1', '2'];
      case PriceUnit.g:
        return ['100', '250', '500', '1000'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final parsedPrice = _parseNumber(_priceCtrl.text) ?? 0;
    final parsedQty = _parseNumber(_baseQtyCtrl.text) ?? 0;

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
                widget.existing == null ? 'Tambah Menu Baru' : 'Kemaskini Menu',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textDark,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Menu',
                  hintText: 'Contoh: Rendang Daging, Sambal Bilis',
                  prefixIcon: Icon(Icons.fastfood_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Sila masukkan nama menu.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'Unit Kiraan Harga',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textDark,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<PriceUnit>(
                segments: PriceUnit.values
                    .map(
                      (u) => ButtonSegment<PriceUnit>(
                        value: u,
                        label: Text(u.label.toUpperCase()),
                      ),
                    )
                    .toList(),
                selected: {_unit},
                onSelectionChanged: (selection) {
                  setState(() {
                    _unit = selection.first;
                    if (_unit == PriceUnit.g &&
                        (_baseQtyCtrl.text == '1' ||
                            _baseQtyCtrl.text == '0.5')) {
                      _baseQtyCtrl.text = '250';
                    } else if (_unit != PriceUnit.g &&
                        (_baseQtyCtrl.text == '250' ||
                            _baseQtyCtrl.text == '500' ||
                            _baseQtyCtrl.text == '100' ||
                            _baseQtyCtrl.text == '1000')) {
                      _baseQtyCtrl.text = '1';
                    }
                  });
                },
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Harga (RM)',
                        prefixText: 'RM ',
                      ),
                      validator: (value) {
                        final numValue = _parseNumber(value ?? '');
                        if (numValue == null || numValue <= 0) {
                          return 'Harga tidak sah';
                        }
                        return null;
                      },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(8, 16, 8, 0),
                    child: Text(
                      'setiap',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextFormField(
                      controller: _baseQtyCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Kuantiti (${_unit.label})',
                        suffixText: _unit.label,
                      ),
                      validator: (value) {
                        final numValue = _parseNumber(value ?? '');
                        if (numValue == null || numValue <= 0) {
                          return 'Kuantiti tidak sah';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _quickBaseQtySuggestions.map((preset) {
                  final selected = _baseQtyCtrl.text.trim() == preset;
                  return ChoiceChip(
                    label: Text('$preset${_unit.label}'),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _baseQtyCtrl.text = preset);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.cream,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calculate_outlined,
                      color: AppTheme.maroon,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pratonton harga',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            parsedPrice > 0 && parsedQty > 0
                                ? '${AppFormatters.rm(parsedPrice)} setiap '
                                    '${AppFormatters.qty(parsedQty)}${_unit.label}'
                                : 'Masukkan harga dan kuantiti',
                            style: const TextStyle(
                              color: AppTheme.textDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        widget.existing == null
                            ? 'Tambah Menu'
                            : 'Kemaskini Menu',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
 