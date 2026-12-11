import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class RuledLinesPainter extends CustomPainter {
  final double lineHeight;
  final double topOffset;
  final double marginX;

  RuledLinesPainter({
    required this.lineHeight,
    required this.topOffset,
    required this.marginX,
  });

  @override
  void paint(Canvas canvas, Size size) {
    Paint linePaint = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;

    double y = topOffset;
    while (y < size.height) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
      y += lineHeight;
    }

    // Red margin line, like a school notebook
    Paint marginPaint = Paint()
      ..color = const Color(0x55B04A3C)
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(marginX, 0), Offset(marginX, size.height), marginPaint);
  }

  @override
  bool shouldRepaint(RuledLinesPainter oldDelegate) {
    return oldDelegate.lineHeight != lineHeight ||
        oldDelegate.topOffset != topOffset ||
        oldDelegate.marginX != marginX;
  }
}

class RuledPaper extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;

  const RuledPaper({super.key, required this.controller,this.hintText = 'Tap the mic or start writing...',});

  static const double lineHeight = 36;
  static const double fontSize = 20;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFBF6EA),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: CustomPaint(
        painter: RuledLinesPainter(
          lineHeight: lineHeight,
          topOffset: 8 + lineHeight - 9,
          marginX: 40,
        ),
        child: TextField(
          controller: controller,
          minLines: 12,
          maxLines: null,
          cursorColor: AppColors.leather,
          style: AppTheme.handwriting(size: fontSize),
          strutStyle: const StrutStyle(
            fontSize: fontSize,
            height: lineHeight / fontSize,
            forceStrutHeight: true,
          ),
          decoration: InputDecoration(
            border: InputBorder.none,
            contentPadding: const EdgeInsets.fromLTRB(52, 8, 16, 8),
            hintText: hintText,
            hintStyle: AppTheme.handwriting(
              size: fontSize,
              color: AppColors.line,
            ),
          ),
        ),
      ),
    );
  }
}