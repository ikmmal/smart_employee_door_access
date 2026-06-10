import 'package:flutter/material.dart';

import '../../core/theme/vertex_palette.dart';

/// A single item used by [PremiumBottomNav].
class PremiumNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const PremiumNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Floating, premium dark-glass bottom navigation bar.
///
/// Matches the LoginScreen aesthetic:
///   * floating rounded pill with neon glow and glass surface
///   * active tab uses the Vertex brand gradient with strong glow
///   * label expands only on the active tab for a cinematic feel
class PremiumBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;
  final List<PremiumNavItem> items;

  const PremiumBottomNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final compactMode = items.length >= 5 || (items.length >= 4 && screenWidth < 430);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Container(
          height: compactMode ? 68 : 72,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF0F1A38).withValues(alpha: 0.92),
                const Color(0xFF0B1024).withValues(alpha: 0.92),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.10),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: VertexPalette.primaryBlue.withValues(alpha: 0.22),
                blurRadius: 34,
                spreadRadius: -4,
                offset: const Offset(0, 18),
              ),
              BoxShadow(
                color: VertexPalette.accentMagenta.withValues(alpha: 0.18),
                blurRadius: 40,
                offset: const Offset(0, 24),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Stack(
              children: [
                Positioned(
                  top: -30,
                  left: -10,
                  child: IgnorePointer(
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            VertexPalette.primaryBlue.withValues(alpha: 0.22),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -30,
                  right: -10,
                  child: IgnorePointer(
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            VertexPalette.accentMagenta.withValues(
                              alpha: 0.22,
                            ),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (int i = 0; i < items.length; i++)
                        Expanded(
                          child: _buildItem(i, items[i], compactMode: compactMode),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItem(
    int index,
    PremiumNavItem item, {
    required bool compactMode,
  }) {
    final isSelected = currentIndex == index;

    return GestureDetector(
      onTap: () => onChanged(index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: EdgeInsets.symmetric(
          horizontal: compactMode ? 8 : (isSelected ? 14 : 10),
          vertical: compactMode ? 9 : 10,
        ),
        decoration: BoxDecoration(
          gradient: isSelected ? VertexPalette.brandGradient : null,
          borderRadius: BorderRadius.circular(22),
          border: isSelected
              ? Border.all(
                  color: Colors.white.withValues(alpha: 0.24),
                  width: 1,
                )
              : null,
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: VertexPalette.primaryBlue.withValues(alpha: 0.55),
                    blurRadius: 22,
                    spreadRadius: 1,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: VertexPalette.accentMagenta.withValues(alpha: 0.40),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              scale: isSelected ? 1.14 : 1.0,
              child: Icon(
                isSelected ? item.activeIcon : item.icon,
                color: isSelected
                    ? Colors.white
                    : VertexPalette.textSecondary.withValues(alpha: 0.80),
                size: compactMode ? 20 : 22,
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              child: isSelected && !compactMode
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: 8),
                        Text(
                          item.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 12.5,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
