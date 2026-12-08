import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:taptrack/ui/widgets/scanner_halo.dart';

export 'package:taptrack/ui/widgets/scanner_halo.dart' show ScannerGlowState;

/// Three-dimensional BatStateU PVC student ID card with ambient scan glow.
class PvcIdCard3D extends StatefulWidget {
  const PvcIdCard3D({super.key, required this.glowState});

  final ScannerGlowState glowState;

  @override
  State<PvcIdCard3D> createState() => _PvcIdCard3DState();
}

class _PvcIdCard3DState extends State<PvcIdCard3D> {
  static const _restingTilt = Offset(-0.05, 0.05);
  Offset _tilt = _restingTilt;

  void _resetTilt() => setState(() => _tilt = _restingTilt);

  @override
  Widget build(BuildContext context) {
    final card = GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          final nextX = (_tilt.dx + details.delta.dy * 0.0025).clamp(
            -0.14,
            0.14,
          );
          final nextY = (_tilt.dy - details.delta.dx * 0.0025).clamp(
            -0.16,
            0.16,
          );
          _tilt = Offset(nextX, nextY);
        });
      },
      onPanEnd: (_) => _resetTilt(),
      onPanCancel: _resetTilt,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateX(_tilt.dx)
          ..rotateY(_tilt.dy),
        child: Container(
          width: 224,
          height: 352,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 24,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Column(
                  children: [
                    // Crimson top institution band
                    Container(
                      height: 60,
                      color: const Color(0xFFC81D25),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              'assets/images/bsu_logo.jpg',
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'BATANGAS STATE UNIVERSITY',
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  style: TextStyle(
                                    fontFamily: 'Georgia',
                                    color: Colors.white,
                                    fontSize: 9.2,
                                    fontWeight: FontWeight.w700,
                                    height: 1.15,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'The National Engineering University',
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 6.8,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Campus backdrop + centered portrait + right watermark
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/images/campus_bg.jpg',
                            fit: BoxFit.cover,
                          ),
                          Container(
                            color: Colors.white.withValues(alpha: 0.26),
                          ),
                          Positioned(
                            right: -28,
                            top: 12,
                            child: Opacity(
                              opacity: 0.14,
                              child: ClipOval(
                                child: Image.asset(
                                  'assets/images/bsu_logo.jpg',
                                  width: 112,
                                  height: 112,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                          Center(
                            child: Container(
                              width: 98,
                              height: 110,
                              padding: const EdgeInsets.all(2),
                              color: Colors.white,
                              child: const ClipRect(
                                child: CustomPaint(
                                  key: ValueKey('id_portrait_silhouette'),
                                  painter: _PortraitSilhouettePainter(),
                                  child: SizedBox.expand(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Gold divider stripe
                    Container(height: 3, color: const Color(0xFFE2A425)),
                    // Lower crimson placeholder name & program band
                    Container(
                      width: double.infinity,
                      color: const Color(0xFFC81D25),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'JUAN A.\nDELA CRUZ',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Georgia',
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'BS Computer Science',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Georgia',
                              color: Colors.white.withValues(alpha: 0.95),
                              fontSize: 9.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // QR + EMV Chip + ID No. row
                    Container(
                      height: 68,
                      color: Colors.white,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: QrImageView(
                              data: 'BATSTATE-U-00-00000',
                              version: QrVersions.auto,
                              size: 46,
                              padding: EdgeInsets.zero,
                              backgroundColor: Colors.white,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: double.infinity,
                              margin: const EdgeInsets.symmetric(vertical: 6),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE09F1F),
                                borderRadius: BorderRadius.horizontal(
                                  left: Radius.circular(10),
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Row(
                                children: [
                                  CustomPaint(
                                    size: const Size(24, 32),
                                    painter: _EmvChipPainter(),
                                  ),
                                  const SizedBox(width: 9),
                                  const Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'ID No.',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          '00-00000',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Bottom domain strip
                    Container(
                      height: 22,
                      width: double.infinity,
                      color: const Color(0xFF312E2C),
                      alignment: Alignment.center,
                      child: const Text(
                        'www.batstate-u.edu.ph',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                  ],
                ),
                // PVC specular diagonal sheen + subtle grain overlay
                IgnorePointer(
                  child: CustomPaint(painter: _PvcFinishOverlayPainter(_tilt)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return ScannerHalo(state: widget.glowState, cornerRadius: 14, child: card);
  }
}

class _EmvChipPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(4),
    );
    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF3D57C), Color(0xFFC89B2B), Color(0xFFF5DF92)],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(rect, fill);

    final line = Paint()
      ..color = const Color(0x99735212)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(rect, line);
    canvas.drawLine(
      Offset(0, size.height * 0.34),
      Offset(size.width, size.height * 0.34),
      line,
    );
    canvas.drawLine(
      Offset(0, size.height * 0.66),
      Offset(size.width, size.height * 0.66),
      line,
    );
    canvas.drawLine(
      Offset(size.width * 0.5, 0),
      Offset(size.width * 0.5, size.height),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PvcFinishOverlayPainter extends CustomPainter {
  const _PvcFinishOverlayPainter(this.tilt);
  final Offset tilt;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final highlight = Offset(
      size.width * (.53 - tilt.dy * 3.4),
      size.height * (.47 + tilt.dx * 2.8),
    );
    final direction = Offset(size.width * .30, size.height * .22);
    final gloss = Paint()
      ..shader =
          const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0x00FFFFFF),
              Color(0x13FFFFFF),
              Color(0x46FFFFFF),
              Color(0x25FFFFFF),
              Color(0x00FFFFFF),
            ],
            stops: [0, .36, .49, .57, 1],
          ).createShader(
            Rect.fromPoints(highlight - direction, highlight + direction),
          );
    canvas.drawRect(bounds, gloss);

    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x95FFFFFF), Color(0x28FFFFFF), Color(0x08FFFFFF)],
      ).createShader(bounds);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds.deflate(.8), const Radius.circular(13)),
      rim,
    );

    final rng = math.Random(1903);
    final grain = Paint()..color = const Color(0x08FFFFFF);
    for (var i = 0; i < 240; i++) {
      final dx = rng.nextDouble() * size.width;
      final dy = rng.nextDouble() * size.height;
      canvas.drawRect(Rect.fromLTWH(dx, dy, 1.1, 1.1), grain);
    }
  }

  @override
  bool shouldRepaint(_PvcFinishOverlayPainter oldDelegate) =>
      oldDelegate.tilt != tilt;
}

/// Crisp vector studio-portrait silhouette of a male student for the ID card
/// placeholder photo frame.
class _PortraitSilhouettePainter extends CustomPainter {
  const _PortraitSilhouettePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final rect = Offset.zero & size;

    // Clean studio ID backdrop gradient
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFEDF2F8), Color(0xFFD5DFEB)],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // Subtle studio backlight halo behind the head
    final studioGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.18),
        radius: 0.72,
        colors: [
          Colors.white.withValues(alpha: 0.65),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, studioGlow);

    // Unified dark slate silhouette paint with gentle vertical depth
    final silhouettePaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF334155), Color(0xFF1E293B)],
      ).createShader(rect);

    // 1. Shoulders & collared torso
    final torso = Path()
      ..moveTo(w * 0.04, h * 1.03)
      ..cubicTo(w * 0.06, h * 0.84, w * 0.14, h * 0.77, w * 0.28, h * 0.74)
      ..quadraticBezierTo(w * 0.36, h * 0.72, w * 0.39, h * 0.68)
      ..lineTo(w * 0.61, h * 0.68)
      ..quadraticBezierTo(w * 0.64, h * 0.72, w * 0.72, h * 0.74)
      ..cubicTo(w * 0.86, h * 0.77, w * 0.94, h * 0.84, w * 0.96, h * 1.03)
      ..close();
    canvas.drawPath(torso, silhouettePaint);

    // Subtle collared shirt V-neckline detail for an official ID look
    final collar = Path()
      ..moveTo(w * 0.39, h * 0.70)
      ..lineTo(cx, h * 0.81)
      ..lineTo(w * 0.61, h * 0.70)
      ..lineTo(w * 0.57, h * 0.68)
      ..lineTo(cx, h * 0.77)
      ..lineTo(w * 0.43, h * 0.68)
      ..close();
    canvas.drawPath(
      collar,
      Paint()
        ..isAntiAlias = true
        ..color = const Color(0xFF475569).withValues(alpha: 0.55),
    );

    // 2. Neck
    final neck = Path()
      ..moveTo(w * 0.405, h * 0.56)
      ..lineTo(w * 0.595, h * 0.56)
      ..quadraticBezierTo(w * 0.60, h * 0.66, w * 0.625, h * 0.71)
      ..quadraticBezierTo(cx, h * 0.755, w * 0.375, h * 0.71)
      ..quadraticBezierTo(w * 0.40, h * 0.66, w * 0.405, h * 0.56)
      ..close();
    canvas.drawPath(neck, silhouettePaint);

    // 3. Subtle ear contours
    final leftEar = Rect.fromCenter(
      center: Offset(w * 0.305, h * 0.445),
      width: w * 0.068,
      height: h * 0.115,
    );
    final rightEar = Rect.fromCenter(
      center: Offset(w * 0.695, h * 0.445),
      width: w * 0.068,
      height: h * 0.115,
    );
    canvas.drawOval(leftEar, silhouettePaint);
    canvas.drawOval(rightEar, silhouettePaint);

    // 4. Structured male head & jawline silhouette with neat short hair crown
    final head = Path()
      // Crown & subtle short side-swept hair contour
      ..moveTo(w * 0.312, h * 0.415)
      ..cubicTo(w * 0.295, h * 0.31, w * 0.318, h * 0.215, w * 0.382, h * 0.175)
      ..cubicTo(w * 0.44, h * 0.142, w * 0.555, h * 0.14, w * 0.622, h * 0.18)
      ..cubicTo(w * 0.684, h * 0.22, w * 0.705, h * 0.31, w * 0.688, h * 0.415)
      // Right cheek & structured jawline to chin
      ..cubicTo(w * 0.682, h * 0.49, w * 0.655, h * 0.555, w * 0.585, h * 0.598)
      ..quadraticBezierTo(w * 0.535, h * 0.628, cx, h * 0.628)
      // Left jawline & cheek back to temple
      ..quadraticBezierTo(w * 0.465, h * 0.628, w * 0.415, h * 0.598)
      ..cubicTo(w * 0.345, h * 0.555, w * 0.318, h * 0.49, w * 0.312, h * 0.415)
      ..close();
    canvas.drawPath(head, silhouettePaint);

    // Subtle crisp inner frame hairline inside the white photo border
    canvas.drawRect(
      rect.deflate(0.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0xFFBCC8D6),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
