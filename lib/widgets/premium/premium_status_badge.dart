import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Rounded pill-shaped status badge with a real colored glow.
///
/// Used across the app for Active / Inactive / Success / Error / neutral states.
enum PremiumBadgeVariant { success, error, neutral, info }

class PremiumStatusBadge extends StatelessWidget {
  final String label;
  final PremiumBadgeVariant variant;
  final IconData? icon;
  final bool showDot;

  const PremiumStatusBadge({
    super.key,
    required this.label,
    this.variant = PremiumBadgeVariant.success,
    this.icon,
    this.showDot = true,
  });

  /// Convenience constructor that picks the variant from a boolean.
  factory PremiumStatusBadge.active({
    required bool isActive,
    String activeLabel = 'ACTIVE',
    String inactiveLabel = 'INACTIVE',
  }) {
    return PremiumStatusBadge(
      label: isActive ? activeLabel : inactiveLabel,
      variant: isActive
          ? PremiumBadgeVariant.success
          : PremiumBadgeVariant.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _config();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: cfg.gradient,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.55),
          width: 1,
        ),
        boxShadow: cfg.glow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(icon, size: 12, color: Colors.white),
            )
          else if (showDot)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.9),
                      blurRadius: 6,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  _BadgeCfg _config() {
    switch (variant) {
      case PremiumBadgeVariant.success:
        return _BadgeCfg(
          gradient: AppColors.successGradient,
          glow: AppShadows.glow(AppColors.success, blur: 18, spread: 1),
        );
      case PremiumBadgeVariant.error:
        return _BadgeCfg(
          gradient: AppColors.errorGradient,
          glow: AppShadows.glow(AppColors.error, blur: 18, spread: 1),
        );
      case PremiumBadgeVariant.neutral:
        return _BadgeCfg(
          gradient: const LinearGradient(
            colors: [Color(0xFF64748B), Color(0xFF94A3B8)],
          ),
          glow: AppShadows.glow(const Color(0xFF64748B), blur: 14),
        );
      case PremiumBadgeVariant.info:
        return _BadgeCfg(
          gradient: AppColors.primaryGradient,
          glow: AppShadows.glow(AppColors.accentIndigo, blur: 18, spread: 1),
        );
    }
  }
}

class _BadgeCfg {
  final Gradient gradient;
  final List<BoxShadow> glow;
  _BadgeCfg({required this.gradient, required this.glow});
}
