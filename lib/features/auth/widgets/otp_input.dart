import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:larnes_mobile/app/theme/parent_theme.dart';
import 'package:larnes_mobile/features/auth/theme/auth_theme.dart';

class OtpInput extends StatefulWidget {
  const OtpInput({
    super.key,
    required this.controller,
    this.length = 6,
    this.useWebAuthStyle = false,
  });

  final TextEditingController controller;
  final int length;
  final bool useWebAuthStyle;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  late final List<FocusNode> _nodes;
  late final List<TextEditingController> _cells;

  static const _legacyCellHeight = 56.0;
  static const _legacyCellRadius = 10.0;

  @override
  void initState() {
    super.initState();
    _nodes = List.generate(widget.length, (index) {
      final node = FocusNode();
      node.addListener(() {
        if (mounted) {
          setState(() {});
        }
      });
      return node;
    });
    _cells = List.generate(widget.length, (_) => TextEditingController());
    _syncFromParent(widget.controller.text);
    widget.controller.addListener(_onParentChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onParentChanged);
    for (final node in _nodes) {
      node.dispose();
    }
    for (final cell in _cells) {
      cell.dispose();
    }
    super.dispose();
  }

  void _onParentChanged() => _syncFromParent(widget.controller.text);

  void _syncFromParent(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '').split('');
    for (var i = 0; i < widget.length; i++) {
      final digit = i < digits.length ? digits[i] : '';
      if (_cells[i].text != digit) {
        _cells[i].text = digit;
      }
    }
  }

  void _emit() {
    final code = _cells.map((c) => c.text).join();
    if (widget.controller.text != code) {
      widget.controller.text = code;
    }
  }

  void _onChanged(int index, String value) {
    if (value.isEmpty) {
      _emit();
      return;
    }
    // An IME can paste the entire code into any focused cell.
    final start = value.length >= widget.length ? 0 : index;
    if (start == 0 && value.length >= widget.length) {
      for (final cell in _cells) {
        cell.clear();
      }
    }
    var next = start;
    for (final digit in value.split('')) {
      if (next == widget.length) break;
      _cells[next++].text = digit;
    }
    _nodes[next == widget.length ? next - 1 : next].requestFocus();
    _emit();
  }

  void _backspaceFrom(int index) {
    if (index <= 0) {
      return;
    }
    _cells[index - 1].text = '';
    _nodes[index - 1].requestFocus();
    _emit();
  }

  KeyEventResult _onCellKeyEvent(int index, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }

    if (_cells[index].text.isEmpty && index > 0) {
      _backspaceFrom(index);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  BoxDecoration _cellBoxDecoration(bool isFocused) {
    if (widget.useWebAuthStyle) {
      return BoxDecoration(
        color: isFocused ? const Color(0xFFF8FAFF) : AuthColors.surfaceStrong,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isFocused
              ? AuthColors.cobalt
              : const Color.fromRGBO(26, 29, 46, 0.18),
        ),
        boxShadow: isFocused
            ? const [
                BoxShadow(
                  color: Color.fromRGBO(52, 91, 255, 0.16),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : null,
      );
    }

    return BoxDecoration(
      color: ParentColors.surface,
      borderRadius: BorderRadius.circular(_legacyCellRadius),
      border: Border.all(
        color: isFocused ? ParentColors.shell : ParentColors.line,
        width: isFocused ? 1.5 : 1,
      ),
      boxShadow: isFocused
          ? const [
              BoxShadow(
                color: ParentColors.focusRing,
                blurRadius: 0,
                spreadRadius: 3,
              ),
            ]
          : null,
    );
  }

  static const _hiddenFieldDecoration = InputDecoration(
    counterText: '',
    isCollapsed: true,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    disabledBorder: InputBorder.none,
    errorBorder: InputBorder.none,
    focusedErrorBorder: InputBorder.none,
    contentPadding: EdgeInsets.zero,
  );

  TextStyle get _digitStyle {
    if (widget.useWebAuthStyle) {
      return GoogleFonts.inter(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1,
        color: AuthColors.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
    }

    return GoogleFonts.onest(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      height: 1,
      color: ParentColors.ink,
    );
  }

  Widget _buildCell(int index) {
    final isFocused = _nodes[index].hasFocus;

    final cell = DecoratedBox(
      decoration: _cellBoxDecoration(isFocused),
      child: Center(
        child: Focus(
          onKeyEvent: (node, event) => _onCellKeyEvent(index, event),
          child: TextField(
            controller: _cells[index],
            focusNode: _nodes[index],
            textAlign: TextAlign.center,
            textAlignVertical: TextAlignVertical.center,
            style: _digitStyle,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            decoration: _hiddenFieldDecoration,
            inputFormatters: [
              _OtpCellFormatter(
                length: widget.length,
                onBackspaceWhenEmpty: () => _backspaceFrom(index),
              ),
            ],
            onChanged: (value) => _onChanged(index, value),
          ),
        ),
      ),
    );

    if (widget.useWebAuthStyle) {
      return Expanded(child: AspectRatio(aspectRatio: 1, child: cell));
    }

    return Expanded(
      child: SizedBox(height: _legacyCellHeight, child: cell),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      textDirection: TextDirection.ltr,
      children: [
        for (var index = 0; index < widget.length; index++) ...[
          if (index > 0) SizedBox(width: widget.useWebAuthStyle ? 8 : 8),
          _buildCell(index),
        ],
      ],
    );
  }
}

class _OtpCellFormatter extends TextInputFormatter {
  const _OtpCellFormatter({
    required this.length,
    required this.onBackspaceWhenEmpty,
  });
  final int length;

  final VoidCallback onBackspaceWhenEmpty;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (oldValue.text.isEmpty && newValue.text.isEmpty) {
      onBackspaceWhenEmpty();
    }

    var digits = newValue.text
        .replaceAllMapped(
          RegExp('[٠-٩۰-۹]'),
          (m) => (m[0]!.codeUnitAt(0) & 15).toString(),
        )
        .replaceAll(RegExp(r'\D'), '');
    if (oldValue.text.isNotEmpty &&
        oldValue.selection.isCollapsed &&
        digits.length > 1 &&
        digits.length != length) {
      digits = oldValue.selection.baseOffset == 0
          ? digits.substring(0, digits.length - 1)
          : digits.substring(1);
    }
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}
