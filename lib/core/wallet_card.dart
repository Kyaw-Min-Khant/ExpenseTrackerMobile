// The jade "wallet card": gradient, banknote guilloche lines, soft coloured shadow.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'palette.dart';

class WalletCard extends StatelessWidget {
  const new({
    super.key,
    required this.child,
    this.danger = false,
    this.padding = const EdgeInsets.fromLTRB(22, 22, 22, 20),
    this.radius = 28,
    this.onTap,
  });

  final Widget child;

  /// Lacquer red instead of jade (over budget, negative net).
  final bool danger;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final top = danger ? Palette.overHero : Palette.hero;
    final bottom = danger ? Palette.overHeroDeep : Palette.heroDeep;
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [top, bottom]),
        boxShadow: [BoxShadow(color: bottom.withValues(alpha: 0.18), blurRadius: 20, offset: const Offset(0, 6))],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(
            painter: const _Guilloche(),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Interlaced sine waves, like the security print on a banknote.
class _Guilloche extends CustomPainter {
  const _Guilloche();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withValues(alpha: 0.07);
    for (var i = 0; i < 14; i++) {
      final path = Path();
      final baseY = size.height * (0.25 + i * 0.045);
      final phase = i * 0.45;
      for (double x = 0; x <= size.width; x += 4) {
        final y = baseY + math.sin(x / size.width * math.pi * 3 + phase) * size.height * 0.12;
        x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_Guilloche old) => false;
}
