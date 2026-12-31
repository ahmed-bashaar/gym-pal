import 'package:material_ui/material_ui.dart';

/// Parses SVG path data that uses only absolute M, L, C and Z (what
/// tool/form_art writes). Throws [FormatException] on anything else.
Path parsePathData(String pathData) => _PathParser(pathData).parse();

/// One letter, or one number such as "-2.5", ".5" or "1e-3".
final _tokenPattern = RegExp(r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?');

class _PathParser {
  final List<String> _tokens;
  int _position = 0;

  _PathParser(String pathData) : _tokens = [for (final match in _tokenPattern.allMatches(pathData)) match[0]!];

  Path parse() {
    final path = Path();
    var command = '';
    while (_position < _tokens.length) {
      if (_isAtCommand) {
        command = _tokens[_position];
        _position++;
      }
      switch (command) {
        case 'M':
          path.moveTo(_nextNumber(), _nextNumber());
          command = 'L'; // Extra pairs after M are lines (SVG rule).
        case 'L':
          path.lineTo(_nextNumber(), _nextNumber());
        case 'C':
          path.cubicTo(_nextNumber(), _nextNumber(), _nextNumber(), _nextNumber(), _nextNumber(), _nextNumber());
        case 'Z':
          path.close();
          command = ''; // Z takes no numbers, so any that follow are an error.
        default:
          throw FormatException('Unsupported path command "$command"');
      }
    }
    return path;
  }

  bool get _isAtCommand => double.tryParse(_tokens[_position]) == null;

  double _nextNumber() {
    if (_position >= _tokens.length) throw const FormatException('Path data ends mid-command');

    final token = _tokens[_position];
    _position++;
    final number = double.tryParse(token);
    if (number == null) throw FormatException('Expected a number, got $token');
    return number;
  }
}
