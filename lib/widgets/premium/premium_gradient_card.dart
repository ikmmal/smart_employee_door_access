import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Universal premium card with two variants:
///   * gradient (primary brand gradient with deep glow)
///   * plain   (white surface with a soft card shadow)
///
/// When [gradient] is true, content rendered inside automatically sits
/// above subtle decorative circles for extra depth (like fintech hero
/// cards). Disable with [decorative] = false.
class PremiumGradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final bool gradient;
  final bool decorative;
  final Gradient? customGradient;
  final List<BoxShadow>? shadows;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final BoxBorder? border;

  const PremiumGradientCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.margin,
    this.borderRadius = 24,
    this.gradient = false,
    this.decorative = true,
    this.customGradient,
    this.shadows,
    this.onTap,
    this.backgroundColor,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);

    final defaultShadows =
        gradient ? AppShadows.deepBrandGlow : AppShadows.card;

    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient ? null : (backgroundColor ?? Colors.white),
        gradient:
            gradient ? (customGradient ?? AppColors.primaryGradient) : null,
        borderRadius: radius,
        border: border ??
            (gradient
                ? Border.all(color: Colors.white.withValues(alpha: 0.18), width: 1)
                : Border.all(color: AppColors.borderSoft, width: 1)),
        boxShadow: shadows ?? defaultShadows,
      ),
      child: gradient && decorative
          ? _WithDecor(radius: radius, child: child)
          : child,
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: content,
        ),
      );
    }

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: content,
    );
  }
}

/// Internal helper that paints subtle decorative circles behind the child,
/// clipped to the card radius for a premium hero look.
class _WithDecor extends StatelessWidget {
  final Widget child;
  final BorderRadius radius;
  const _WithDecor({required this.radius, required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -30,
            child: _blob(140, Colors.white.withValues(alpha: 0.08)),
          ),
          Positioned(
            bottom: -50,
            right: 40,
            child: _blob(100, Colors.white.withValues(alpha: 0.05)),
          ),
          Positioned(
            top: 30,
            left: -40,
            child: _blob(120, AppColors.accentViolet.withValues(alpha: 0.12)),
          ),
          child,
        ],
      ),
    );
  }

  Widget _blob(double size, Color color) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
        ),
      );
}
