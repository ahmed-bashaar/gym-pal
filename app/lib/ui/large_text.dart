import 'package:material_ui/material_ui.dart';

const _largeTextScale = 1.5;

/// True when the phone's text size is so large that side-by-side items should stack.
bool usesLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) > _largeTextScale;
