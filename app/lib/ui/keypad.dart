import 'package:material_ui/material_ui.dart';

import '../logic/targets.dart' show formatKg;
import 'theme.dart';
import 'widgets.dart';

const _decimalPoint = '.';
const _backspace = '⌫';
const _keyRows = [
  ['1', '2', '3'],
  ['4', '5', '6'],
  ['7', '8', '9'],
  [_decimalPoint, '0', _backspace],
];

/// Digits and the decimal point together.
const _maxTypedLength = 6;

/// Numeric keypad sheet: 0-9 . ⌫ and Done. Returns null when closed.
Future<double?> showKeypad(BuildContext context, String title, double initial, String unit, {bool decimal = false}) =>
    showGpSheet<double>(
      context,
      builder: (_) => _Keypad(title: title, initial: initial, unit: unit, decimal: decimal),
    );

class _Keypad extends StatefulWidget {
  final String title;
  final double initial;
  final String unit;
  final bool decimal;

  const _Keypad({required this.title, required this.initial, required this.unit, required this.decimal});

  @override
  State<_Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<_Keypad> {
  /// Empty until the first key; the initial value shows, and Done returns it, until then.
  String _typed = '';

  void _press(String key) => setState(() {
    switch (key) {
      case _backspace:
        if (_typed.isNotEmpty) _typed = _typed.substring(0, _typed.length - 1);
      case _decimalPoint:
        if (!_typed.contains(_decimalPoint)) _typed = _typed.isEmpty ? '0.' : '$_typed.';
      default:
        if (_typed.length < _maxTypedLength) _typed += key;
    }
  });

  bool _isEnabled(String key) => key != _decimalPoint || widget.decimal;

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(space3, 0, space3, space4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: space1),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(widget.title, style: GpText.title.copyWith(color: colors.ink)),
                  ),
                  Text(
                    _typed.isEmpty ? formatKg(widget.initial) : _typed,
                    style: GpText.numLg.copyWith(color: _typed.isEmpty ? colors.inkMuted : colors.ink),
                  ),
                  const SizedBox(width: space1),
                  Text(widget.unit, style: GpText.body.copyWith(color: colors.inkMuted)),
                ],
              ),
            ),
            const SizedBox(height: space3),
            for (final keys in _keyRows)
              Row(
                children: [
                  for (final key in keys)
                    Expanded(child: _KeypadKey(key, onTap: _isEnabled(key) ? () => _press(key) : null)),
                ],
              ),
            const SizedBox(height: space3),
            GpButton(
              'Done',
              xl: true,
              onPressed: () => Navigator.pop(context, double.tryParse(_typed) ?? widget.initial),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeypadKey extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _KeypadKey(this.label, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;

    return Padding(
      padding: const EdgeInsets.all(space1),
      child: Material(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(radiusMd),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: tapXl),
            child: Center(
              child: label == _backspace
                  ? Icon(Icons.backspace_outlined, color: colors.ink, semanticLabel: 'Delete')
                  : Text(label, style: GpText.numMd.copyWith(color: onTap == null ? colors.inkMuted : colors.ink)),
            ),
          ),
        ),
      ),
    );
  }
}
