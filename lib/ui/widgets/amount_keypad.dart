/// Compact decimal numeric keypad for the deposit/withdrawal sheet.
/// Keeps input as an exact string so `parseAmountInput` enforces minor-unit rules.
library;

import 'package:flutter/material.dart';

import '../../core/theme/palette.dart';
import '../../services/haptics.dart';
import 'pressable.dart';

const String keypadBackspace = 'back';

/// Apply one keypad tap to the raw decimal amount string.
String applyKeypadKey(String current, String key) {
  if (key == keypadBackspace) {
    if (current.isEmpty) return '';
    return current.substring(0, current.length - 1);
  }
  final dotIndex = current.indexOf('.');
  final commaIndex = current.indexOf(',');
  final hasDecimal =
      dotIndex >= 0 ||
      (commaIndex >= 0 &&
          current.length - commaIndex <= 3 &&
          !current.contains('.'));
  if (key == '.') {
    if (hasDecimal) return current;
    final trimmed = current.trim();
    if (trimmed.isEmpty) return '0.';
    return '$trimmed.';
  }
  if (key.length != 1 || key.codeUnitAt(0) < 48 || key.codeUnitAt(0) > 57) {
    return current;
  }
  final sep = current.contains('.') ? '.' : null;
  if (sep != null) {
    final idx = current.lastIndexOf(sep);
    final decimals = current.length - idx - 1;
    if (decimals >= 2) return current;
    return '$current$key';
  }
  if (current == '0') return key;
  final digitsOnly = current.replaceAll(RegExp(r'\D'), '');
  if (digitsOnly.length >= 14) return current;
  return '$current$key';
}

class AmountKeypad extends StatelessWidget {
  const AmountKeypad({super.key, required this.palette, required this.onKey});

  final Palette palette;
  final ValueChanged<String> onKey;

  static const List<List<String>> _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', keypadBackspace],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < _rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 6),
          Row(
            children: [
              for (var c = 0; c < _rows[r].length; c++) ...[
                if (c > 0) const SizedBox(width: 6),
                Expanded(child: _keyButton(_rows[r][c])),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _keyButton(String key) {
    final isBack = key == keypadBackspace;
    final label = isBack
        ? 'Backspace'
        : key == '.'
        ? 'Decimal point'
        : key;
    return Pressable(
      onTap: () {
        Haptics.tap();
        onKey(key);
      },
      semantics: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isBack || key == '.'
              ? palette.surface.withAlpha(0x99)
              : palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: isBack
            ? Icon(Icons.backspace_outlined, size: 20, color: palette.muted)
            : Text(
                key,
                style: TextStyle(
                  fontFamily: 'Bricolage Grotesque',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: key == '.' ? palette.muted : palette.foreground,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
      ),
    );
  }
}
