import 'package:flutter/material.dart';
import '../../theme/colors.dart';
import '../crayon_strokes.dart';

enum HomeIcon { chat, details, close }

class HomeIconButton extends StatelessWidget {
  const HomeIconButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });
  final HomeIcon icon;
  final String label;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: CustomPaint(size: const Size.square(28), painter: _HomePainter(icon)),
  );
}

class _HomePainter extends CustomPainter {
  const _HomePainter(this.icon);
  final HomeIcon icon;
  @override
  void paint(Canvas canvas, Size size) {
    final crayon = CrayonStrokes(canvas, seed: 41);
    final path = Path();
    switch (icon) {
      case HomeIcon.chat:
        path
          ..moveTo(5, 18)
          ..cubicTo(-6, -2, 31, -3, 25, 15)
          ..quadraticBezierTo(23, 22, 13, 21)
          ..lineTo(6, 26)
          ..close();
        crayon.wash(path, PawmateColors.rose);
        path
          ..moveTo(9, 11)
          ..lineTo(19, 11)
          ..moveTo(10, 15)
          ..lineTo(15, 15);
      case HomeIcon.details:
        path
          ..moveTo(2, 13)
          ..lineTo(14, 2)
          ..lineTo(26, 13)
          ..lineTo(23, 13)
          ..lineTo(23, 25)
          ..lineTo(5, 24)
          ..lineTo(5, 13)
          ..close();
        crayon.wash(path, PawmateColors.mint);
        path
          ..moveTo(11, 24)
          ..lineTo(11, 16)
          ..lineTo(17, 16)
          ..lineTo(17, 24);
      case HomeIcon.close:
        path
          ..moveTo(5, 5)
          ..lineTo(23, 23)
          ..moveTo(22, 5)
          ..lineTo(5, 22);
    }
    crayon.stroke(path, PawmateColors.ink, width: 2.3);
  }

  @override
  bool shouldRepaint(_HomePainter oldDelegate) => oldDelegate.icon != icon;
}
