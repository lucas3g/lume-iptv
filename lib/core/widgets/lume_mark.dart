import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Símbolo do Lume: uma tela com o sol nascendo na borda de baixo.
class LumeMark extends StatelessWidget {
  const LumeMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _LumeMarkPainter());
}

class _LumeMarkPainter extends CustomPainter {
  const _LumeMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 28;
    final screen = RRect.fromLTRBR(2 * s, 5 * s, 26 * s, 21 * s, Radius.circular(4 * s));
    final stroke = Paint()
      ..color = AppColors.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * s
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRRect(screen);
    canvas.drawCircle(Offset(14 * s, 21 * s), 6 * s, Paint()..color = AppColors.accent);
    canvas.restore();
    canvas.drawRRect(screen, stroke);
    canvas.drawLine(Offset(10 * s, 25 * s), Offset(18 * s, 25 * s), stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
