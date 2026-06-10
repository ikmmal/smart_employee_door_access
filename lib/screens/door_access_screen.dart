import 'dart:async';

import 'package:flutter/material.dart';

import '../access/door_portal_policy.dart';
import '../core/theme/vertex_palette.dart';
import '../models/door_access_option.dart';
import 'home_screen.dart';
import '../widgets/premium/vertex_backdrop.dart';

/// Door tiles + shared bridge / HCE flow via [HomeScreenState.triggerDoorAccess].
class DoorAccessScreen extends StatelessWidget {
  const DoorAccessScreen({
    super.key,
    required this.homeScreenKey,
    required this.doorPortalNotifier,
  });

  final GlobalKey<HomeScreenState> homeScreenKey;
  final ValueNotifier<DoorPortalSnapshot?> doorPortalNotifier;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VertexPalette.darkNavy,
      body: Stack(
        children: [
          const VertexBackdrop(),
          SafeArea(
            child: ValueListenableBuilder<DoorPortalSnapshot?>(
              valueListenable: doorPortalNotifier,
              builder: (context, snapshot, _) {
                if (snapshot == null) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: VertexPalette.primaryBlue,
                    ),
                  );
                }
                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(0, 18, 0, 140),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: VertexPalette.primaryBlue,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: VertexPalette.primaryBlue
                                            .withValues(alpha: 0.7),
                                        blurRadius: 10,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'VERTEX ACCESS'.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: VertexPalette.primaryBlue,
                                    letterSpacing: 1.6,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Door Access',
                              style: VertexPalette.h1,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap a door, then wave at the reader',
                              style: VertexPalette.subtle.copyWith(
                                color: VertexPalette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      _DoorAccessGlassSection(
                        snapshot: snapshot,
                        homeScreenKey: homeScreenKey,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DoorAccessGlassSection extends StatelessWidget {
  const _DoorAccessGlassSection({
    required this.snapshot,
    required this.homeScreenKey,
  });

  final DoorPortalSnapshot snapshot;
  final GlobalKey<HomeScreenState> homeScreenKey;

  Widget _neonPill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.14),
        border: Border.all(color: color.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: VertexPalette.glassCard(radius: 22, glowAlpha: 0.12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('Door Access', style: VertexPalette.title),
                const Spacer(),
                _neonPill(
                  icon: Icons.badge_rounded,
                  label: snapshot.employeeId,
                  color: VertexPalette.primaryBlue,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Role: ${snapshot.userRole}',
              style: VertexPalette.subtle.copyWith(
                color: VertexPalette.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            ...DoorAccessOption.all.map((door) => _DoorTile(
                  door: door,
                  allowed: snapshot.canAccessDoor(door.key),
                  selected:
                      DoorPortalPolicy.normalizeDoorKey(snapshot.selectedDoorKey) ==
                          DoorPortalPolicy.normalizeDoorKey(door.key),
                  onTap: () {
                    final host = homeScreenKey.currentState;
                    if (host != null) {
                      unawaited(host.triggerDoorAccess(door));
                    }
                  },
                )),
          ],
        ),
      ),
    );
  }
}

class _DoorTile extends StatelessWidget {
  const _DoorTile({
    required this.door,
    required this.allowed,
    required this.selected,
    required this.onTap,
  });

  final DoorAccessOption door;
  final bool allowed;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent =
        allowed ? door.color : VertexPalette.textFaint;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: VertexPalette.deepNavy.withValues(alpha: 0.55),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.95)
                  : accent.withValues(alpha: allowed ? 0.35 : 0.18),
              width: selected ? 1.4 : 1.0,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.28),
                      blurRadius: 16,
                      offset: const Offset(0, 7),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: allowed ? 0.20 : 0.12),
                  border: Border.all(
                    color: accent.withValues(alpha: allowed ? 0.48 : 0.20),
                  ),
                ),
                child: Icon(door.icon, color: accent, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      door.title,
                      style: TextStyle(
                        color: allowed
                            ? VertexPalette.textPrimary
                            : VertexPalette.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      door.subtitle,
                      style: const TextStyle(
                        color: VertexPalette.textFaint,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: accent.withValues(alpha: allowed ? 0.16 : 0.10),
                  border: Border.all(
                    color: accent.withValues(alpha: allowed ? 0.45 : 0.22),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.nfc_rounded,
                      size: 12,
                      color: accent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      allowed ? 'TAP TO WAVE' : 'TAP TO TRY',
                      style: TextStyle(
                        color: accent,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
