import 'dart:math';
import 'package:flutter/material.dart';
import 'ui.dart';

/// Smooth area/line chart for a short series, drawn in-app (no external service).
class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.values, required this.labels, this.color = kAmber, this.height = 150, this.showValues = false});
  final bool showValues;
  final List<double> values;
  final List<String> labels;
  final Color color;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _TrendPainter(values, labels, color, showValues)));
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.v, this.l, this.c, this.sv);
  final bool sv;
  final List<double> v;
  final List<String> l;
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    if (v.isEmpty) return;
    const bottom = 20.0;
    final top = sv ? 24.0 : 8.0;
    final h = s.height - bottom - top;
    final mx = max(1.0, v.reduce(max));
    final dx = v.length == 1 ? 0.0 : s.width / (v.length - 1);
    Offset pt(int i) => Offset(v.length == 1 ? s.width / 2 : dx * i, top + h - (v[i] / mx) * h);
    final grid = Paint()..color = kMuted.withValues(alpha: .18)..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = top + h * i / 3;
      canvas.drawLine(Offset(0, y), Offset(s.width, y), grid);
    }
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < v.length; i++) {
      final a = pt(i - 1), b = pt(i);
      final mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final area = Path.from(path)..lineTo(pt(v.length - 1).dx, top + h)..lineTo(pt(0).dx, top + h)..close();
    canvas.drawPath(area, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.withValues(alpha: .35), c.withValues(alpha: 0)]).createShader(Rect.fromLTWH(0, top, s.width, h)));
    canvas.drawPath(path, Paint()..color = c..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round);
    for (var i = 0; i < v.length; i++) {
      canvas.drawCircle(pt(i), 4.5, Paint()..color = Colors.white);
      canvas.drawCircle(pt(i), 3, Paint()..color = c);
      if (sv) {
        final vp = TextPainter(text: TextSpan(text: v[i].round().toString(), style: const TextStyle(color: kInk, fontSize: 11.5, fontWeight: FontWeight.w800)), textDirection: TextDirection.ltr)..layout();
        vp.paint(canvas, Offset((pt(i).dx - vp.width / 2).clamp(0.0, s.width - vp.width), pt(i).dy - 8 - vp.height));
      }
      final tp = TextPainter(text: TextSpan(text: l[i], style: const TextStyle(color: kMuted, fontSize: 10.5)), textDirection: TextDirection.ltr)..layout();
      final x = (pt(i).dx - tp.width / 2).clamp(0.0, s.width - tp.width);
      tp.paint(canvas, Offset(x, s.height - 15));
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter o) => o.v != v || o.c != c || o.sv != sv;
}

/// Ring showing a 0..1 share, with a centered label.
class Donut extends StatelessWidget {
  const Donut({super.key, required this.value, required this.label, this.color = kGood, this.size = 110});
  final double value;
  final String label;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
          painter: _DonutPainter(value.clamp(0, 1), color),
          child: Center(child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: size / 5.2)))));
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.v, this.c);
  final double v;
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(8, 8, s.width - 16, s.height - 16);
    final bg = Paint()..color = c.withValues(alpha: .14)..style = PaintingStyle.stroke..strokeWidth = 12;
    canvas.drawArc(r, 0, 2 * pi, false, bg);
    canvas.drawArc(r, -pi / 2, 2 * pi * v, false, Paint()..color = c..style = PaintingStyle.stroke..strokeWidth = 12..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _DonutPainter o) => o.v != v || o.c != c;
}

/// Frame with corner brackets and a scan line, drawn over the meter photo.
class ScanFrame extends StatefulWidget {
  const ScanFrame({super.key, required this.child, required this.scanning, this.captured});
  final Widget child;
  final bool scanning;
  final String? captured; // shown in the bottom bar once a reading is found
  @override
  State<ScanFrame> createState() => _ScanFrameState();
}

class _ScanFrameState extends State<ScanFrame> with SingleTickerProviderStateMixin {
  late final AnimationController ctl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(children: [
          Positioned.fill(child: widget.child),
          Positioned.fill(child: Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .15), Colors.black.withValues(alpha: .35)])))),
          Positioned.fill(child: AnimatedBuilder(animation: ctl, builder: (_, __) => CustomPaint(painter: _FramePainter(widget.scanning ? ctl.value : null, widget.captured != null)))),
          if (widget.captured != null || widget.scanning)
            Positioned(
                left: 0, right: 0, bottom: 0,
                child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    color: kInk.withValues(alpha: .88),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(widget.captured != null ? icf('check') : ic('gauge'), color: widget.captured != null ? kGood : kAmber, size: 18),
                      const SizedBox(width: 8),
                      Text(widget.captured != null ? widget.captured! : '...', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    ]))),
        ]),
      );
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.scan, this.ok);
  final double? scan;
  final bool ok;
  @override
  void paint(Canvas canvas, Size s) {
    final col = ok ? kGood : kAmber;
    final r = Rect.fromLTWH(s.width * .12, s.height * .18, s.width * .76, s.height * .54);
    final p = Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round;
    const k = 26.0;
    for (final (x, y, sx, sy) in [(r.left, r.top, 1.0, 1.0), (r.right, r.top, -1.0, 1.0), (r.left, r.bottom, 1.0, -1.0), (r.right, r.bottom, -1.0, -1.0)]) {
      canvas.drawLine(Offset(x, y), Offset(x + k * sx, y), p);
      canvas.drawLine(Offset(x, y), Offset(x, y + k * sy), p);
    }
    if (scan != null) {
      final y = r.top + r.height * scan!;
      canvas.drawRect(Rect.fromLTRB(r.left, y - 14, r.right, y), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [col.withValues(alpha: 0), col.withValues(alpha: .35)]).createShader(Rect.fromLTRB(r.left, y - 14, r.right, y)));
      canvas.drawLine(Offset(r.left, y), Offset(r.right, y), Paint()..color = col..strokeWidth = 2.5);
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter o) => o.scan != scan || o.ok != ok;
}
