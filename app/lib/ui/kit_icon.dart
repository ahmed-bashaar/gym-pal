import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

/// Kit icon for a plan line.
IconData kitIcon(Kit kit) => switch (kit) {
  Kit.gym => Icons.fitness_center,
  Kit.dumbbells => Icons.sports_gymnastics,
  Kit.none => Icons.self_improvement,
};
