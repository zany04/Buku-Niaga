import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';

class ModalAwalGuide {
  ModalAwalGuide._();

  static const String _keyDialogSeen = 'modal_awal_guide_dialog_seen';
  static const String _keyBannerDismissed = 'modal_awal_guide_banner_dismissed';

  /// Shows the first-time guide dialog once when modal awal is not set yet.
  static Future<void> maybeShow({
    required BuildContext context,
    required bool hasModalAwal,
    required VoidCallback onSetupNow,
  }) async {
    if (hasModalAwal) return;

    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool(_keyDialogSeen) ?? false;
    if (seen || !context.mounted) return;

    await prefs.setBool(_keyDialogSeen, true);
    if (!context.mounted) return;

    final goToSetup = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const _ModalAwalGuideDialog(),
    );

    if (goToSetup == true && context.mounted) {
      onSetupNow();
    }
  }

  /// Returns true if the inline guide banner on Kewangan should be shown.
  static Future<bool> shouldShowBanner({required bool hasModalAwal}) async {
    if (hasModalAwal) return false;
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(_keyBannerDismissed) ?? false);
  }

  /// Hides the inline banner when the user taps the close (X) icon.
  static Future<void> dismissBanner() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyBannerDismissed, true);
  }

  /// Call temporarily while testing so the popup and banner appear again.
  static Future<void> resetForTesting() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyDialogSeen);
    await prefs.remove(_keyBannerDismissed);
  }
}

class _ModalAwalGuideDialog extends StatelessWidget {
  const _ModalAwalGuideDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardWhite,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.maroonTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.account_balance_wallet_outlined,
              color: AppTheme.maroon,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Tetapkan Modal Awal',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textDark,
              ),
            ),
          ),
        ],
      ),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Langkah pertama sebelum mula merekod jualan dan perbelanjaan di BukuNiaga:',
              style: TextStyle(
                fontSize: 13.5,
                color: AppTheme.textDark,
                height: 1.35,
              ),
            ),
            SizedBox(height: 12),
            _GuideStepRow(
              number: '1',
              text: 'Masukkan jumlah duit mula niaga (contoh: RM300 atau RM500).',
            ),
            SizedBox(height: 8),
            _GuideStepRow(
              number: '2',
              text: 'BukuNiaga guna angka ini untuk kira baki modal dan untung rugi bulanan dengan tepat.',
            ),
            SizedBox(height: 8),
            _GuideStepRow(
              number: '3',
              text: 'Boleh ubah semula bila-bila masa di tab Kewangan.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Nanti Dulu'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.maroon,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          label: const Text('Tetapkan Sekarang'),
        ),
      ],
    );
  }
}

class _GuideStepRow extends StatelessWidget {
  final String number;
  final String text;

  const _GuideStepRow({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppTheme.maroonTint,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.maroon,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.textMuted,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// Inline card shown at the top of Kewangan until modal awal is set or dismissed.
class ModalAwalGuideBanner extends StatelessWidget {
  final VoidCallback onTapSetup;
  final VoidCallback onDismiss;

  const ModalAwalGuideBanner({
    super.key,
    required this.onTapSetup,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.maroon),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lightbulb_outline,
                color: AppTheme.maroon,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Belum tetapkan Modal Awal?',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textDark,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Tutup panduan',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(
                  Icons.close,
                  size: 18,
                  color: AppTheme.textMuted,
                ),
                onPressed: onDismiss,
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Tetapkan modal permulaan perniagaan anda supaya baki tunai dan kiraan untung rugi lebih tepat.',
            style: TextStyle(
              fontSize: 12.5,
              color: AppTheme.textMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.maroon,
                foregroundColor: Colors.white,
              ),
              onPressed: onTapSetup,
              icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
              label: const Text('Tetapkan Modal Awal'),
            ),
          ),
        ],
      ),
    );
  }
}
