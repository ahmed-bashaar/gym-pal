import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import 'muscle_thumb.dart';
import 'theme.dart';

/// Leading widget of an exercise row (editor and built plan): its focus areas.
/// Hidden from screen readers: the row already reads the name.
Widget exerciseThumb(BuildContext context, Exercise exercise) => ExcludeSemantics(
  child: Padding(
    padding: const EdgeInsets.only(right: space2),
    child: FocusThumb.exercise(exercise.id, size: 44),
  ),
);
