import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:taptrack/data/models/models.dart';

enum ScannerGlowState {
  waiting(Color(0xFF3B82F6)),
  scanned(Color(0xFF22C55E)),
  late(Color(0xFFF59E0B)),
  error(Color(0xFFEF4444));

  const ScannerGlowState(this.color);
  final Color color;
}

/// Three-dimensional BatStateU PVC student ID card with ambient scan glow.
class PvcIdCard3D extends StatefulWidget {
  const PvcIdCard3D({
    super.key,
    required this.glowState,
    this.student,
    this.motion,
    this.intensity,
  });

  final ScannerGlowState glowState;
  final Student? student;
  final Listenable? motion;
  final double Function()? intensity;

  @override
  State<PvcIdCard3D> createState() => _PvcIdCard3DState();
}

class _PvcIdCard3DState extends State<PvcIdCard3D> {
  Offset _tilt = const Offset(-0.05, 0.05);

  @override
  Widget build(BuildContext context) {
    final glow = widget.glowState.color;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final student = widget.student;
    final srCode = student?.srCode ?? '—';
    final portrait = SizedBox(
      width: 98,
      height: 106,
      child: CustomPaint(
        painter: _PortraitPainter(glow, widget.motion, widget.intensity),
      ),
    );

    return GestureDetector(
      onPanUpdate: reduced
          ? null
          : (details) {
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
      onPanEnd: reduced
          ? null
          : (_) => setState(() => _tilt = const Offset(-0.05, 0.05)),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateX(_tilt.dx)
          ..rotateY(_tilt.dy),
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          width: 224,
          height: 352,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: glow.withValues(alpha: 0.12),
                blurRadius: 46,
                spreadRadius: 6,
              ),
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
                          Center(child: portrait),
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
                          AnimatedSwitcher(
                            duration: duration,
                            child: Text(
                              student?.fullName.toUpperCase() ?? 'STUDENT ID',
                              key: ValueKey(student?.fullName),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          AnimatedSwitcher(
                            duration: duration,
                            child: Text(
                              student?.program ?? 'Batangas State University',
                              key: ValueKey(student?.program),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.95),
                                fontSize: 9.5,
                              ),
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
                            child: AnimatedSwitcher(
                              duration: duration,
                              // Printed card reference; the attendance codec rejects this format.
                              child: student == null
                                  ? const SizedBox.square(
                                      dimension: 46,
                                      child: Icon(
                                        Icons.qr_code_2_rounded,
                                        color: Color(0xFF777D87),
                                      ),
                                    )
                                  : QrImageView(
                                      key: ValueKey(srCode),
                                      data: 'BATSTATE-U-$srCode',
                                      version: QrVersions.auto,
                                      size: 46,
                                      padding: EdgeInsets.zero,
                                      backgroundColor: Colors.white,
                                    ),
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
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'ID No.',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        AnimatedSwitcher(
                                          duration: duration,
                                          child: Text(
                                            srCode,
                                            key: ValueKey(srCode),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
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

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.color, Listenable? motion, this.intensity)
    : super(repaint: motion);
  final Color color;
  final double Function()? intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * .34);
    final silhouette = Path()
      ..addOval(Rect.fromCircle(center: center, radius: size.width * .155))
      ..moveTo(size.width * .16, size.height * .82)
      ..cubicTo(
        size.width * .17,
        size.height * .52,
        size.width * .83,
        size.height * .52,
        size.width * .84,
        size.height * .82,
      )
      ..close();
    final light = intensity?.call() ?? .75;
    canvas.drawPath(
      silhouette,
      Paint()
        ..color = color.withValues(alpha: .8 * light)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      silhouette,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, Color.lerp(color, const Color(0xFF131824), .45)!],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      silhouette,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = Color.lerp(color, Colors.white, .52)!,
    );
  }

  @override
  bool shouldRepaint(_PortraitPainter old) => old.color != color;
}

class _PvcFinishOverlayPainter extends CustomPainter {
  const _PvcFinishOverlayPainter(this.tilt);
  final Offset tilt;
  @override
  void paint(Canvas canvas, Size size) {
    final sheen = Paint()
      ..shader = LinearGradient(
        begin: Alignment(-0.9 + tilt.dy * 4, -1.0 + tilt.dx * 4),
        end: Alignment(0.85 + tilt.dy * 4, 0.9 + tilt.dx * 4),
        colors: const [
          Color(0x28FFFFFF),
          Color(0x0DFFFFFF),
          Color(0x00FFFFFF),
          Color(0x1EFFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: const [0.0, 0.24, 0.45, 0.64, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sheen);

    // Subtle matte PVC micro-grain speckles
    final rng = math.Random(1903);
    final grain = Paint()..color = const Color(0x08FFFFFF);
    for (var i = 0; i < 240; i++) {
      final dx = rng.nextDouble() * size.width;
      final dy = rng.nextDouble() * size.height;
      canvas.drawRect(Rect.fromLTWH(dx, dy, 1.1, 1.1), grain);
    }
  }

  @override
  bool shouldRepaint(_PvcFinishOverlayPainter old) => old.tilt != tilt;
}
