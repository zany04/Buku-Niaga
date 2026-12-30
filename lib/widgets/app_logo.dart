import 'dart:io';

import 'package:flutter/material.dart';

import '../services/business_profile_service.dart';
import '../theme/app_theme.dart';

class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({
    super.key,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<BusinessProfile>(
      valueListenable: BusinessProfileService.instance.notifier,
      builder: (context, profile, _) {
        final borderRadius = BorderRadius.circular(size * 0.24);

        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppTheme.cream,
            borderRadius: borderRadius,
            border: Border.all(color: AppTheme.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: profile.hasCustomLogo
              ? Image.file(
                  File(profile.logoPath!),
                  key: ValueKey(profile.logoPath),
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _defaultIcon(),
                )
              : _defaultIcon(),
        );
      },
    );
  }

  Widget _defaultIcon() {
    return ColoredBox(
      color: AppTheme.creamDark,
      child: Center(
        child: Icon(
          Icons.storefront_rounded,
          color: AppTheme.maroon,
          size: size * 0.56,
        ),
      ),
    );
  }
}
