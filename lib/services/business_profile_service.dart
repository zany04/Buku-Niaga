import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BusinessProfile {
  static const String defaultName = 'BukuNiaga';

  final String name;
  final String? logoPath;

  const BusinessProfile({
    this.name = defaultName,
    this.logoPath,
  });

  String get displayName {
    final trimmed = name.trim();
    return trimmed.isEmpty ? defaultName : trimmed;
  }

  bool get hasCustomLogo =>
      logoPath != null && logoPath!.isNotEmpty && File(logoPath!).existsSync();
}

class BusinessProfileService {
  BusinessProfileService._();

  static final BusinessProfileService instance = BusinessProfileService._();

  static const String _keyName = 'business_name';
  static const String _keyLogoPath = 'business_logo_path';

  final ValueNotifier<BusinessProfile> notifier =
      ValueNotifier<BusinessProfile>(const BusinessProfile());

  BusinessProfile get current => notifier.value;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedName = prefs.getString(_keyName) ?? BusinessProfile.defaultName;
    final savedLogoPath = prefs.getString(_keyLogoPath);

    final validLogoPath =
        savedLogoPath != null && File(savedLogoPath).existsSync()
            ? savedLogoPath
            : null;

    if (savedLogoPath != null && validLogoPath == null) {
      await prefs.remove(_keyLogoPath);
    }

    notifier.value = BusinessProfile(
      name: savedName,
      logoPath: validLogoPath,
    );
  }

  Future<void> saveName(String newName) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = newName.trim();
    final finalName = trimmed.isEmpty ? BusinessProfile.defaultName : trimmed;

    await prefs.setString(_keyName, finalName);
    notifier.value = BusinessProfile(
      name: finalName,
      logoPath: current.logoPath,
    );
  }

  Future<void> saveLogoFromFile(String sourcePath) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final ext = p.extension(sourcePath).toLowerCase();
    final safeExt = ext.isEmpty ? '.png' : ext;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final targetPath = p.join(docsDir.path, 'business_logo_$timestamp$safeExt');

    await File(sourcePath).copy(targetPath);

    final oldPath = current.logoPath;
    if (oldPath != null && oldPath != targetPath) {
      try {
        final oldFile = File(oldPath);
        if (oldFile.existsSync()) {
          await oldFile.delete();
        }
      } catch (_) {
        // Ignore cleanup errors for old logo files.
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLogoPath, targetPath);

    notifier.value = BusinessProfile(
      name: current.name,
      logoPath: targetPath,
    );
  }

  Future<void> resetLogo() async {
    final oldPath = current.logoPath;
    if (oldPath != null) {
      try {
        final oldFile = File(oldPath);
        if (oldFile.existsSync()) {
          await oldFile.delete();
        }
      } catch (_) {
        // Ignore cleanup errors.
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyLogoPath);

    notifier.value = BusinessProfile(
      name: current.name,
      logoPath: null,
    );
  }
}
