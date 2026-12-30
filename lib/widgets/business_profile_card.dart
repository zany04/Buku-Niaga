import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/business_profile_service.dart';
import '../theme/app_theme.dart';
import 'app_logo.dart';

class BusinessProfileCard extends StatefulWidget {
  const BusinessProfileCard({super.key});

  @override
  State<BusinessProfileCard> createState() => _BusinessProfileCardState();
}

class _BusinessProfileCardState extends State<BusinessProfileCard> {
  final _picker = ImagePicker();
  late final TextEditingController _nameCtrl;
  bool _isSavingName = false;
  bool _isUpdatingLogo = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(
      text: BusinessProfileService.instance.current.displayName,
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    setState(() => _isUpdatingLogo = true);
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;

      await BusinessProfileService.instance.saveLogoFromFile(picked.path);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logo perniagaan berjaya dikemas kini.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih logo: $e')),
      );
    } finally {
      if (mounted) setState(() => _isUpdatingLogo = false);
    }
  }

  Future<void> _resetLogo() async {
    setState(() => _isUpdatingLogo = true);
    try {
      await BusinessProfileService.instance.resetLogo();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logo dikembalikan ke ikon asal.')),
      );
    } finally {
      if (mounted) setState(() => _isUpdatingLogo = false);
    }
  }

  Future<void> _saveName() async {
    FocusScope.of(context).unfocus();
    setState(() => _isSavingName = true);
    try {
      await BusinessProfileService.instance.saveName(_nameCtrl.text);
      _nameCtrl.text = BusinessProfileService.instance.current.displayName;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama perniagaan berjaya disimpan.')),
      );
    } finally {
      if (mounted) setState(() => _isSavingName = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<BusinessProfile>(
      valueListenable: BusinessProfileService.instance.notifier,
      builder: (context, profile, _) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Profil Perniagaan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Nama dan logo ini akan dipaparkan di seluruh aplikasi.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const AppLogo(size: 76),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _isUpdatingLogo ? null : _pickLogo,
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 18,
                            ),
                            label: Text(
                              _isUpdatingLogo ? 'Memproses...' : 'Pilih Logo',
                            ),
                          ),
                          if (profile.hasCustomLogo)
                            OutlinedButton.icon(
                              onPressed: _isUpdatingLogo ? null : _resetLogo,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.statusCancelled,
                              ),
                              icon: const Icon(Icons.delete_outline, size: 18),
                              label: const Text('Buang'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Nama Perniagaan',
                    hintText: 'Contoh: BizManage, Dapur Kak Ani',
                    prefixIcon: Icon(Icons.storefront_outlined),
                    counterText: '',
                  ),
                  onSubmitted: (_) => _saveName(),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _isSavingName ? null : _saveName,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: Text(
                    _isSavingName ? 'Menyimpan...' : 'Simpan Nama',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
