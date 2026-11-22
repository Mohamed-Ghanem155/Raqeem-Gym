import 'dart:math' as math;

import 'package:flutter/material.dart';

/// شخصية كرتونية ثلاثية الأبعاد تمارس تمرين بايسبس بالدمبل.
/// مرسومة بالكامل بـ CustomPainter بإضاءة حجمية ولمعات لامعة.
class AnimatedGymAthlete extends StatefulWidget {
  final double size;

  const AnimatedGymAthlete({super.key, this.size = 132});

  @override
  State<AnimatedGymAthlete> createState() => _AnimatedGymAthleteState();
}

class _AnimatedGymAthleteState extends State<AnimatedGymAthlete>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Semantics(
      label: 'شخصية كرتونية ثلاثية الأبعاد ترفع دمبل وتؤدي تمرين بايسبس',
      image: true,
      child: ExcludeSemantics(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              painter: _AthletePainter(reduceMotion ? 0.55 : _controller.value),
            ),
          ),
        ),
      ),
    );
  }
}

class _AthletePainter extends CustomPainter {
  final double t;
  const _AthletePainter(this.t);

  // Skin
  static const _sk0 = Color(0xFFFFE8CF);
  static const _sk1 = Color(0xFFF5BF92);
  static const _sk2 = Color(0xFFE09A63);
  static const _sk3 = Color(0xFFC2703D);

  // Hair
  static const _hr0 = Color(0xFF6D4C41);
  static const _hr1 = Color(0xFF3E2723);
  static const _hr2 = Color(0xFF1B0F0D);

  // Shirt (palette blue)
  static const _sh0 = Color(0xFFA5D8FF);
  static const _sh1 = Color(0xFF4F8EF7);
  static const _sh2 = Color(0xFF2563EB);
  static const _sh3 = Color(0xFF1E40AF);

  // Shorts
  static const _pt0 = Color(0xFF475569);
  static const _pt1 = Color(0xFF1E293B);
  static const _pt2 = Color(0xFF0B1220);

  // Dumbbell
  static const _am0 = Color(0xFFFFF3BF);
  static const _am1 = Color(0xFFFBBF24);
  static const _am2 = Color(0xFFB45309);
  static const _mt0 = Color(0xFFF1F5F9);
  static const _mt1 = Color(0xFF94A3B8);
  static const _mt2 = Color(0xFF334155);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 200.0;
    canvas.save();
    canvas.scale(s);

    final phase = t * math.pi * 2;
    final bob = math.sin(phase * 2) * 1.2;
    final sway = math.sin(phase) * 0.6;
    final lCurl = Curves.easeInOut.transform(0.5 - 0.5 * math.cos(phase));
    final rCurl = Curves.easeInOut.transform(0.5 + 0.5 * math.cos(phase));

    // Ambient glow behind character
    _radial(canvas, const Offset(100, 105), 88, const [
      Color(0x385BA8FF),
      Color(0x002563EB),
    ]);

    // Floor shadow
    _ellipse(
      canvas,
      Rect.fromCenter(
        center: const Offset(100, 194),
        width: 78 - bob * 2,
        height: 12,
      ),
      const [Color(0x55000000), Color(0x00000000)],
      radial: true,
    );

    canvas.save();
    canvas.translate(sway, -bob);

    _legs(canvas);
    _shorts(canvas);
    _torso(canvas);
    _head(canvas, phase);
    _arm(canvas, left: false, curl: rCurl);
    _arm(canvas, left: true, curl: lCurl);
    _sparkles(canvas, phase, lCurl, rCurl);

    canvas.restore();
    canvas.restore();
  }

  // ---------------- legs & shoes ----------------

  void _legs(Canvas canvas) {
    _limb(canvas, const Offset(86, 142), const Offset(82, 170), 15, const [
      _sk0,
      _sk1,
      _sk3,
    ]);
    _limb(canvas, const Offset(82, 170), const Offset(79, 188), 11, const [
      _sk0,
      _sk1,
      _sk2,
    ], sheen: true);
    _limb(canvas, const Offset(114, 142), const Offset(118, 170), 15, const [
      _sk1,
      _sk2,
      _sk3,
    ]);
    _limb(canvas, const Offset(118, 170), const Offset(121, 188), 11, const [
      _sk1,
      _sk2,
      _sk3,
    ], sheen: true);

    _knee(canvas, const Offset(81.5, 168));
    _knee(canvas, const Offset(118.5, 168));

    _shoe(canvas, const Offset(78, 189), -1);
    _shoe(canvas, const Offset(122, 189), 1);
  }

  void _knee(Canvas canvas, Offset c) {
    _ellipse(
      canvas,
      Rect.fromCenter(center: c, width: 13, height: 10),
      const [_sk0, _sk1],
      radial: true,
      center: const Alignment(-0.3, -0.4),
    );
  }

  void _shoe(Canvas canvas, Offset c, double dir) {
    // sole
    _rr(
      canvas,
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c + const Offset(0, 4), width: 28, height: 8),
        const Radius.circular(4),
      ),
      const [Color(0xFFFFFFFF), Color(0xFFCBD5E1)],
    );
    // body
    _rr(
      canvas,
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: c + Offset(dir * -1, -1),
          width: 22,
          height: 12,
        ),
        const Radius.circular(6),
      ),
      const [_sh1, _sh2, _sh3],
    );
    // toe cap
    _ellipse(
      canvas,
      Rect.fromCenter(center: c + Offset(dir * 6.5, 1.5), width: 11, height: 8),
      const [Color(0xFFFFFFFF), Color(0xFFE2E8F0)],
      radial: true,
    );
    // laces
    final lp = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c + const Offset(-5, -4), c + const Offset(3, -4), lp);
    canvas.drawLine(c + const Offset(-5, -1), c + const Offset(3, -1), lp);
    _highlight(canvas, c + Offset(dir * -2, -4.5), 4, 2, 0.35);
  }

  // ---------------- shorts ----------------

  void _shorts(Canvas canvas) {
    final p = Path()
      ..moveTo(78, 125)
      ..lineTo(122, 125)
      ..lineTo(126, 149)
      ..quadraticBezierTo(118, 154, 109, 154)
      ..lineTo(100, 147)
      ..lineTo(91, 154)
      ..quadraticBezierTo(82, 154, 74, 149)
      ..close();

    canvas.drawPath(
      p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_pt0, _pt1, _pt2],
          stops: [0.0, 0.45, 1.0],
        ).createShader(p.getBounds()),
    );

    canvas.save();
    canvas.clipPath(p);
    _rectGrad(canvas, const Rect.fromLTRB(103, 125, 126, 154), [
      Colors.transparent,
      Colors.black.withValues(alpha: 0.28),
    ]);
    _highlight(canvas, const Offset(88, 137), 10, 7, 0.13);
    // center seam
    canvas.drawLine(
      const Offset(100, 133),
      const Offset(100, 146),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    // side stripes
    final stripe = Paint()
      ..color = _sh0.withValues(alpha: 0.5)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(79.5, 133), const Offset(76.5, 149), stripe);
    canvas.drawLine(const Offset(120.5, 133), const Offset(123.5, 149), stripe);
    canvas.restore();

    // waistband
    _rr(
      canvas,
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(77, 123, 46, 8),
        const Radius.circular(4),
      ),
      const [_pt0, _pt2],
      vertical: true,
    );
    // drawstring
    final ds = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(97, 129)
        ..quadraticBezierTo(95, 134, 96, 138),
      ds,
    );
    canvas.drawPath(
      Path()
        ..moveTo(103, 129)
        ..quadraticBezierTo(105, 134, 104, 138),
      ds,
    );
  }

  // ---------------- torso ----------------

  void _torso(Canvas canvas) {
    final body = Path()
      ..moveTo(71, 86)
      ..cubicTo(77, 77, 87, 73, 100, 73)
      ..cubicTo(113, 73, 123, 77, 129, 86)
      ..lineTo(124, 120)
      ..cubicTo(122, 131, 112, 135, 100, 135)
      ..cubicTo(88, 135, 78, 131, 76, 120)
      ..close();

    // skin base (shows at shoulders/neck)
    canvas.drawPath(
      body,
      Paint()..shader = _sph(body.getBounds(), const [_sk0, _sk1, _sk2]),
    );

    // neck
    _limb(canvas, const Offset(100, 62), const Offset(100, 82), 17, const [
      _sk0,
      _sk1,
      _sk2,
    ], sheen: false);

    // shirt
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_sh0, _sh1, _sh3],
          stops: [0.0, 0.4, 1.0],
        ).createShader(body.getBounds()),
    );

    canvas.save();
    canvas.clipPath(body);
    _rectGrad(canvas, const Rect.fromLTRB(100, 73, 130, 135), [
      _sh3.withValues(alpha: 0.0),
      _sh3.withValues(alpha: 0.35),
    ]);
    _highlight(canvas, const Offset(86, 94), 16, 12, 0.22);
    // folds
    final fold = Paint()
      ..color = _sh3.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(90, 114), width: 18, height: 8),
      0.2,
      1.2,
      false,
      fold,
    );
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(111, 109), width: 16, height: 7),
      0.5,
      1.0,
      false,
      fold,
    );
    // left rim light
    canvas.drawPath(
      Path()
        ..moveTo(79, 84)
        ..quadraticBezierTo(82, 108, 82, 122),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // neckline
    final neck = Path()
      ..moveTo(86, 76)
      ..cubicTo(88, 89, 94, 93, 100, 93)
      ..cubicTo(106, 93, 112, 89, 114, 76)
      ..cubicTo(108, 73, 92, 73, 86, 76)
      ..close();
    canvas.drawPath(
      neck,
      Paint()..shader = _sph(neck.getBounds(), const [_sk0, _sk1, _sk2]),
    );
    _shadow(canvas, const Offset(100, 75), 10, 3, 0.22);
    canvas.drawPath(
      neck,
      Paint()
        ..color = _sh3.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // chest logo (bolt)
    _bolt(canvas, const Offset(100, 109));

    // outline
    canvas.drawPath(
      body,
      Paint()
        ..color = _sh3.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _bolt(Canvas canvas, Offset c) {
    _radial(canvas, c, 15, [
      _am1.withValues(alpha: 0.35),
      const Color(0x00FBBF24),
    ]);
    final b = Path()
      ..moveTo(c.dx + 2.5, c.dy - 9)
      ..lineTo(c.dx - 5.5, c.dy + 2)
      ..lineTo(c.dx + 0.5, c.dy + 2)
      ..lineTo(c.dx - 2.5, c.dy + 10)
      ..lineTo(c.dx + 6.5, c.dy - 3)
      ..lineTo(c.dx + 0.5, c.dy - 3)
      ..close();
    canvas.drawPath(
      b,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_am0, _am1, _am2],
        ).createShader(b.getBounds()),
    );
  }

  // ---------------- head ----------------

  void _head(Canvas canvas, double phase) {
    canvas.save();
    canvas.translate(100, 74);
    canvas.rotate(math.sin(phase) * 0.012);
    canvas.translate(-100, -74);

    // ears
    for (final x in [72.0, 128.0]) {
      final er = Rect.fromCenter(center: Offset(x, 47), width: 11, height: 15);
      _ellipse(canvas, er, const [_sk0, _sk1, _sk2], radial: true);
      _ellipse(
        canvas,
        Rect.fromCenter(center: Offset(x, 47), width: 5, height: 8),
        [_sk2.withValues(alpha: 0.6), _sk3.withValues(alpha: 0.4)],
        radial: true,
      );
    }

    // head shape
    final head = Path()
      ..moveTo(100, 15)
      ..cubicTo(117, 15, 128, 26, 128, 44)
      ..cubicTo(128, 60, 118, 72, 100, 74)
      ..cubicTo(82, 72, 72, 60, 72, 44)
      ..cubicTo(72, 26, 83, 15, 100, 15)
      ..close();
    canvas.drawPath(
      head,
      Paint()
        ..shader = _sph(
          head.getBounds(),
          const [_sk0, _sk1, _sk2, _sk3],
          stops: const [0.0, 0.38, 0.72, 1.0],
        ),
    );

    canvas.save();
    canvas.clipPath(head);
    _rectGrad(canvas, const Rect.fromLTRB(104, 15, 128, 74), [
      _sk3.withValues(alpha: 0.0),
      _sk3.withValues(alpha: 0.35),
    ]);
    _highlight(canvas, const Offset(84, 49), 10, 9, 0.18);
    _shadow(canvas, const Offset(100, 70), 14, 4, 0.1);
    canvas.restore();

    // hair cap
    final hair = Path()
      ..moveTo(72, 43)
      ..cubicTo(70, 25, 80, 13, 94, 10)
      ..cubicTo(100, 7, 108, 8, 114, 12)
      ..cubicTo(123, 18, 128, 29, 128, 42)
      ..cubicTo(125, 35, 120, 30, 113, 27)
      ..cubicTo(104, 23, 93, 25, 85, 31)
      ..cubicTo(79, 35, 75, 39, 72, 43)
      ..close();
    canvas.drawPath(
      hair,
      Paint()
        ..shader = _sph(hair.getBounds(), const [
          _hr0,
          _hr1,
          _hr2,
        ], center: const Alignment(-0.4, -0.5)),
    );
    // sideburns
    _rr(
      canvas,
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(70.5, 36, 5, 13),
        const Radius.circular(2.5),
      ),
      const [_hr1, _hr2],
      vertical: true,
    );
    _rr(
      canvas,
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(124.5, 36, 5, 13),
        const Radius.circular(2.5),
      ),
      const [_hr1, _hr2],
      vertical: true,
    );
    // hair shine
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(100, 42), radius: 25),
      math.pi * 1.08,
      math.pi * 0.32,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    _highlight(canvas, const Offset(93, 16), 7, 3, 0.15);

    // face
    _face(canvas);

    canvas.restore();
  }

  void _face(Canvas canvas) {
    final brow = Paint()
      ..color = _hr1
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(85, 39)
        ..quadraticBezierTo(89.5, 36, 94.5, 38),
      brow,
    );
    canvas.drawPath(
      Path()
        ..moveTo(105.5, 38)
        ..quadraticBezierTo(110.5, 36, 115, 39),
      brow,
    );

    for (final x in [90.0, 110.0]) {
      final er = Rect.fromCenter(
        center: Offset(x, 47),
        width: 7.5,
        height: 10.5,
      );
      canvas.drawOval(
        er,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.2, -0.3),
            colors: [Color(0xFF5D4037), Color(0xFF1B0F0D)],
          ).createShader(er),
      );
      canvas.drawCircle(
        Offset(x - 1.2, 44.5),
        1.5,
        Paint()..color = Colors.white.withValues(alpha: 0.95),
      );
      canvas.drawCircle(
        Offset(x + 1.3, 49),
        0.7,
        Paint()..color = Colors.white.withValues(alpha: 0.45),
      );
    }

    // nose
    _ellipse(
      canvas,
      Rect.fromCenter(center: const Offset(100, 54), width: 8, height: 6),
      const [_sk0, _sk2],
      radial: true,
      center: const Alignment(-0.3, -0.4),
    );

    // smile
    canvas.drawPath(
      Path()
        ..moveTo(91, 60)
        ..quadraticBezierTo(100, 67.5, 109, 60),
      Paint()
        ..color = const Color(0xFF7A3520)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // cheeks
    _glow(canvas, const Offset(82, 56), 7, 5, const Color(0xFFF87171), 0.16);
    _glow(canvas, const Offset(118, 56), 7, 5, const Color(0xFFF87171), 0.12);

    // chin shadow
    _shadow(canvas, const Offset(100, 74.5), 11, 3, 0.18);
  }

  // ---------------- arms & dumbbell ----------------

  void _arm(Canvas canvas, {required bool left, required double curl}) {
    final shoulder = left ? const Offset(69, 87) : const Offset(131, 87);
    final elbow = left ? const Offset(50, 118) : const Offset(150, 118);
    final down = left ? 82.0 : 98.0;
    final up = left ? -72.0 : 252.0;
    final ang = (down + (up - down) * curl) * math.pi / 180.0;
    final hand = elbow + Offset(math.cos(ang), math.sin(ang)) * 31;

    final skin = left ? const [_sk0, _sk1, _sk3] : const [_sk1, _sk2, _sk3];

    // upper arm
    _limb(canvas, shoulder, elbow, 18, skin);
    // bicep bulge
    final mid = Offset.lerp(shoulder, elbow, 0.45)!;
    _ellipse(
      canvas,
      Rect.fromCenter(center: mid, width: 26, height: 22),
      skin,
      radial: true,
      center: const Alignment(-0.3, -0.4),
    );
    _highlight(canvas, mid + const Offset(-2, -5), 7, 3, 0.14);
    // deltoid
    _ellipse(
      canvas,
      Rect.fromCircle(center: shoulder, radius: 11.5),
      skin,
      radial: true,
      center: const Alignment(-0.3, -0.4),
    );
    // forearm
    _limb(canvas, elbow, hand, 14, skin);

    // wristband
    final dir = hand - elbow;
    final d = dir.distance;
    final perp = Offset(-dir.dy / d, dir.dx / d);
    final wrist = hand - dir / d * 7;
    final band = Paint()
      ..shader = const LinearGradient(
        colors: [_sh0, _sh1, _sh3],
      ).createShader(Rect.fromCenter(center: wrist, width: 18, height: 6))
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(wrist - perp * 6.5, wrist + perp * 6.5, band);

    _dumbbell(canvas, hand, ang);

    // hand
    canvas.save();
    canvas.translate(hand.dx, hand.dy);
    canvas.rotate(ang);
    _ellipse(
      canvas,
      Rect.fromCenter(center: Offset.zero, width: 9, height: 8),
      const [_sk0, _sk1, _sk2],
      radial: true,
    );
    _ellipse(
      canvas,
      Rect.fromCenter(center: const Offset(1.5, -4), width: 5, height: 3.5),
      const [_sk0, _sk1, _sk2],
      radial: true,
    );
    final finger = Paint()
      ..color = _sk3.withValues(alpha: 0.45)
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-2.5, 1.2), const Offset(2.5, 1.2), finger);
    canvas.restore();

    // effort spark at top
    if (curl > 0.82) {
      final a = ((curl - 0.82) / 0.18).clamp(0.0, 1.0);
      _star(canvas, hand + const Offset(0, -16), 3.5 + a * 3, a, _am0);
    }
  }

  void _dumbbell(Canvas canvas, Offset center, double armAng) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(armAng + math.pi / 2);

    // handle
    _rr(
      canvas,
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-13, -2.5, 26, 5),
        const Radius.circular(2.5),
      ),
      const [_mt0, _mt1, _mt2],
      vertical: true,
    );

    for (final side in [-1.0, 1.0]) {
      final pr = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(side * 13.5, 0), width: 8, height: 19),
        const Radius.circular(3),
      );
      _rr(canvas, pr, const [_am0, _am1, _am2]);
      canvas.drawRRect(
        pr,
        Paint()
          ..color = _am2.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      // plate shine
      _rr(
        canvas,
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * 13.5 - 1.6, -4),
            width: 2.2,
            height: 8,
          ),
          const Radius.circular(1.1),
        ),
        [
          Colors.white.withValues(alpha: 0.55),
          Colors.white.withValues(alpha: 0.0),
        ],
        vertical: true,
      );
      canvas.drawCircle(Offset(side * 18, 0), 2.2, Paint()..color = _mt1);
    }
    canvas.restore();
  }

  // ---------------- effects ----------------

  void _sparkles(Canvas canvas, double phase, double l, double r) {
    const xs = [42.0, 158.0, 54.0, 146.0];
    for (var i = 0; i < xs.length; i++) {
      final p = (t + i * 0.23) % 1.0;
      final y = 138 - p * 70;
      final x = xs[i] + math.sin(phase + i) * 3;
      final a = math.sin(p * math.pi) * 0.5;
      final c = i.isEven ? _am0 : Colors.white;
      canvas.drawCircle(
        Offset(x, y),
        4,
        Paint()..color = c.withValues(alpha: a * 0.12),
      );
      canvas.drawCircle(
        Offset(x, y),
        1.4,
        Paint()..color = c.withValues(alpha: a),
      );
    }
  }

  void _star(Canvas canvas, Offset c, double r, double a, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy - r * 0.18, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy + r * 0.18, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy + r * 0.18, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy - r * 0.18, c.dx, c.dy - r)
      ..close();
    canvas.drawCircle(
      c,
      r * 1.8,
      Paint()..color = color.withValues(alpha: a * 0.15),
    );
    canvas.drawPath(p, Paint()..color = color.withValues(alpha: a));
  }

  // ---------------- primitives ----------------

  void _limb(
    Canvas canvas,
    Offset a,
    Offset b,
    double w,
    List<Color> cols, {
    bool sheen = true,
  }) {
    final d = b - a;
    final len = d.distance;
    if (len < 0.1) return;
    var n = Offset(-d.dy / len, d.dx / len);
    if (n.dy > 0) n = -n;
    final r = Rect.fromPoints(a - n * w, b + n * w);
    canvas.drawLine(
      a,
      b,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(n.dx, n.dy),
          end: Alignment(-n.dx, -n.dy),
          colors: cols,
          stops: const [0.0, 0.45, 1.0],
        ).createShader(r)
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round,
    );
    if (sheen) {
      canvas.drawLine(
        a + n * (w * 0.18),
        b + n * (w * 0.18),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.18)
          ..strokeWidth = w * 0.18
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  Shader _sph(
    Rect r,
    List<Color> cols, {
    Alignment center = const Alignment(-0.35, -0.4),
    List<double>? stops,
  }) {
    return RadialGradient(
      center: center,
      radius: 1.05,
      colors: cols,
      stops: stops,
    ).createShader(r);
  }

  void _ellipse(
    Canvas canvas,
    Rect r,
    List<Color> cols, {
    bool radial = false,
    Alignment center = const Alignment(-0.3, -0.4),
  }) {
    canvas.drawOval(
      r,
      Paint()
        ..shader = radial
            ? RadialGradient(
                center: center,
                radius: 1.0,
                colors: cols,
              ).createShader(r)
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: cols,
              ).createShader(r),
    );
  }

  void _rr(Canvas canvas, RRect r, List<Color> cols, {bool vertical = false}) {
    canvas.drawRRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: vertical ? Alignment.topCenter : Alignment.topLeft,
          end: vertical ? Alignment.bottomCenter : Alignment.bottomRight,
          colors: cols,
        ).createShader(r.outerRect),
    );
  }

  void _radial(Canvas canvas, Offset c, double r, List<Color> cols) {
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()..shader = RadialGradient(colors: cols).createShader(rect),
    );
  }

  void _rectGrad(Canvas canvas, Rect r, List<Color> cols) {
    canvas.drawRect(
      r,
      Paint()..shader = LinearGradient(colors: cols).createShader(r),
    );
  }

  void _highlight(Canvas canvas, Offset c, double rx, double ry, double a) {
    final r = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
    canvas.drawOval(
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: a),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(r),
    );
  }

  void _shadow(Canvas canvas, Offset c, double rx, double ry, double a) {
    final r = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
    canvas.drawOval(
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.black.withValues(alpha: a),
            Colors.black.withValues(alpha: 0),
          ],
        ).createShader(r),
    );
  }

  void _glow(
    Canvas canvas,
    Offset c,
    double rx,
    double ry,
    Color col,
    double a,
  ) {
    final r = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
    canvas.drawOval(
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            col.withValues(alpha: a),
            col.withValues(alpha: 0),
          ],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(covariant _AthletePainter old) => old.t != t;
}
