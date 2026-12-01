import 'dart:math';
import 'package:flutter/material.dart';

class CaptchaBox extends StatelessWidget {
  final TextEditingController? controller;
  final String challenge;
  final bool isLoading;
  final VoidCallback? onRefresh;
  final String? labelText;

  const CaptchaBox({
    super.key,
    this.controller,
    this.challenge = '',
    this.isLoading = false,
    this.onRefresh,
    this.labelText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: isLoading
                  ? const Center(
                      child: SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : challenge.isEmpty
                      ? Center(
                          child: Text(
                            'Tap refresh',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 11.5,
                            ),
                          ),
                        )
                      : CustomPaint(
                          painter: _CaptchaPainter(challenge),
                        ),
            ),
          ),
          IconButton(
            tooltip: 'Refresh CAPTCHA',
            padding: const EdgeInsets.symmetric(horizontal: 4),
            constraints: const BoxConstraints(),
            onPressed: isLoading ? null : onRefresh,
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
          const SizedBox(width: 4),
          Expanded(
            flex: 5,
            child: TextFormField(
              controller: controller,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: labelText ?? 'CAPTCHA',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                border: const OutlineInputBorder(),
              ),
              validator: (val) => (val == null || val.trim().isEmpty)
                  ? 'Required'
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _CaptchaPainter extends CustomPainter {
  final String code;
  _CaptchaPainter(this.code);

  @override
  void paint(Canvas canvas, Size size) {
    if (code.isEmpty) return;
    final rng = Random(code.hashCode);
    final linePaint = Paint()..strokeWidth = 1.1;

    for (int i = 0; i < 6; i++) {
      linePaint.color = Colors.grey.withValues(alpha: 0.35);
      canvas.drawLine(
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
        linePaint,
      );
    }

    final dotPaint = Paint()..color = Colors.grey.withValues(alpha: 0.4);
    for (int i = 0; i < 20; i++) {
      canvas.drawCircle(
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
        1.2,
        dotPaint,
      );
    }

    final step = size.width / (code.length + 1);
    for (int i = 0; i < code.length; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: code[i],
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
            letterSpacing: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      canvas.save();
      final x = step * (i + 1) - tp.width / 2;
      final y = (size.height - tp.height) / 2 + (rng.nextDouble() - 0.5) * 6;
      canvas.translate(x + tp.width / 2, y + tp.height / 2);
      canvas.rotate((rng.nextDouble() - 0.5) * 0.4);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CaptchaPainter oldDelegate) =>
      oldDelegate.code != code;
}