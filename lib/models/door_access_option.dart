import 'package:flutter/material.dart';

import '../core/theme/vertex_palette.dart';

/// One selectable door tile (shown on Door Access tab; logic lives in [HomeScreenState]).
class DoorAccessOption {
  const DoorAccessOption({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  static const List<DoorAccessOption> all = [
    DoorAccessOption(
      key: 'production_manager_door',
      title: 'Production Manager',
      subtitle: 'Main production door',
      icon: Icons.factory_rounded,
      color: VertexPalette.accentMagenta,
    ),
    DoorAccessOption(
      key: 'hr_door',
      title: 'HR',
      subtitle: 'Human resource door',
      icon: Icons.groups_rounded,
      color: VertexPalette.primaryBlue,
    ),
    DoorAccessOption(
      key: 'employee_door',
      title: 'Employee',
      subtitle: 'General staff door',
      icon: Icons.badge_rounded,
      color: VertexPalette.success,
    ),
  ];
}
