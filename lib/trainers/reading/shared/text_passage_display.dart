import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'passage.dart';

/// The same TextPainter supplies wrapping, line metrics and paint coordinates.
class TextPassageDisplay extends StatefulWidget {
  const TextPassageDisplay({
    super.key,
    required this.units,
    this.hiddenOrder = 0,
    this.visibleHalf,
    this.upsideDown = false,
    this.hiddenTextOffset,
    this.focusTextOffset,
    this.followReading = false,
    this.centered = false,
  });
  final List<VanishUnit> units;
  final int hiddenOrder;
  final String? visibleHalf;
  final bool upsideDown;
  final int? hiddenTextOffset;
  final int? focusTextOffset;
  final bool followReading;
  final bool centered;

  @override
  State<TextPassageDisplay> createState() => _TextPassageDisplayState();
}

class _TextPassageDisplayState extends State<TextPassageDisplay> {
  final _scroll = ScrollController();
  final _painter = TextPainter(textDirection: TextDirection.ltr);
  final _clock = Stopwatch()..start();
  Duration _manualUntil = Duration.zero;
  bool _userScrolling = false;
  double? _lastTarget;

  bool _handleUserScroll(UserScrollNotification event) {
    if (event.depth != 0) return false;
    final scrolling = event.direction != ScrollDirection.idle;
    if (scrolling || _userScrolling) {
      _manualUntil = _clock.elapsed + const Duration(milliseconds: 650);
      _lastTarget = null;
    }
    _userScrolling = scrolling;
    return false;
  }

  void _followLine(double target, bool reduced) {
    if (target <= 0 || _userScrolling || _clock.elapsed < _manualUntil) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_scroll.hasClients ||
          _userScrolling ||
          _clock.elapsed < _manualUntil) {
        return;
      }
      final top = math.min(target, _scroll.position.maxScrollExtent);
      if (top <= _scroll.offset + 1 ||
          (_lastTarget != null && (top - _lastTarget!).abs() < 1)) {
        return;
      }
      _lastTarget = top;
      if (reduced) {
        _scroll.jumpTo(top);
      } else {
        _scroll.animateTo(
          top,
          duration: const Duration(milliseconds: 190),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _painter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final units = widget.units;
      final upsideDown = widget.upsideDown;
      final centered = upsideDown || widget.centered;
      final width = math.min(896.0, constraints.maxWidth);
      final fontSize = centered
          ? 32.0
          : (width / 24).clamp(22.0, 42.0).toDouble();
      var offset = 0;
      TextSelection? active;
      final declaredOffset = widget.focusTextOffset;
      final follows =
          widget.followReading && (declaredOffset ?? widget.hiddenOrder) > 0;
      final hidden = units.map((unit) {
        final start = offset;
        offset += unit.grapheme.length;
        if (follows &&
            active == null &&
            (declaredOffset == null
                ? unit.order > widget.hiddenOrder
                : offset > declaredOffset) &&
            unit.grapheme.trim().isNotEmpty) {
          active = TextSelection(baseOffset: start, extentOffset: offset);
        }
        return widget.hiddenTextOffset != null
            ? offset <= widget.hiddenTextOffset!
            : unit.order <= widget.hiddenOrder;
      }).toList();
      final painter = _painter
        ..textAlign = centered ? TextAlign.center : TextAlign.start
        ..textScaler = MediaQuery.textScalerOf(context)
        ..text = TextSpan(
          style: DefaultTextStyle.of(context).style.copyWith(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            height: centered ? 1.25 : 1.45,
            color: const Color(0xFF20352D),
          ),
          children: [
            for (var index = 0; index < units.length; index++)
              TextSpan(
                text: units[index].grapheme,
                style: TextStyle(
                  color: hidden[index]
                      ? const Color(0x0020352D)
                      : const Color(0xFF20352D),
                ),
              ),
          ],
        )
        ..layout(maxWidth: width);
      final top = widget.followReading ? 64.0 : 0.0;
      final viewportHeight = constraints.maxHeight;
      final longPassage =
          widget.followReading && painter.height + top + 24 > viewportHeight;
      if (longPassage && active != null) {
        final boxes = painter.getBoxesForSelection(active!);
        if (boxes.isNotEmpty) {
          final line = boxes.first;
          _followLine(
            top + (line.top + line.bottom) / 2 - viewportHeight / 2,
            MediaQuery.disableAnimationsOf(context),
          );
        }
      }
      final passage = Center(
        child: SizedBox(
          width: width,
          height: painter.height,
          child: CustomPaint(
            painter: _PassagePainter(painter, widget.visibleHalf, upsideDown),
          ),
        ),
      );
      return NotificationListener<UserScrollNotification>(
        onNotification: _handleUserScroll,
        child: SingleChildScrollView(
          controller: widget.followReading ? _scroll : null,
          reverse: upsideDown,
          padding: widget.followReading
              ? EdgeInsets.only(
                  top: top,
                  bottom: 24 + (longPassage ? viewportHeight / 2 : 0),
                )
              : null,
          child: widget.followReading
              ? passage
              : ConstrainedBox(
                  constraints: BoxConstraints(minHeight: viewportHeight),
                  child: passage,
                ),
        ),
      );
    },
  );
}

class _PassagePainter extends CustomPainter {
  _PassagePainter(this.text, this.visibleHalf, this.upsideDown);
  final TextPainter text;
  final String? visibleHalf;
  final bool upsideDown;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (upsideDown) {
      canvas.translate(size.width, size.height);
      canvas.rotate(math.pi);
    }
    if (visibleHalf != null) {
      final path = Path();
      for (final line in text.computeLineMetrics()) {
        final height = line.ascent + line.descent;
        final top =
            line.baseline -
            line.ascent +
            (visibleHalf == 'bottom' ? height * 0.35 : 0);
        path.addRect(Rect.fromLTWH(0, top, size.width, height * 0.65));
      }
      canvas.clipPath(path);
    }
    text.paint(canvas, Offset.zero);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PassagePainter oldDelegate) => true;
}
