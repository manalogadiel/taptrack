import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

enum ScannerGlowState { waiting, scanned, error }

/// Three-dimensional BatStateU PVC student ID card with ambient scan glow.
class PvcIdCard3D extends StatefulWidget {
  const PvcIdCard3D({super.key, required this.glowState});

  final ScannerGlowState glowState;

  @override
  State<PvcIdCard3D> createState() => _PvcIdCard3DState();
}

class _PvcIdCard3DState extends State<PvcIdCard3D>
    with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  Offset _tilt = const Offset(-0.05, 0.05);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  Color get _glowColor {
    switch (widget.glowState) {
      case ScannerGlowState.waiting:
        return const Color(0xFF3B82F6);
      case ScannerGlowState.scanned:
        return const Color(0xFF22C55E);
      case ScannerGlowState.error:
        return const Color(0xFFEF4444);
    }
  }

  @override
  Widget build(BuildContext context) {
    final glow = _glowColor;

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
      onPanEnd: (_) => setState(() => _tilt = const Offset(-0.05, 0.05)),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateX(_tilt.dx)
          ..rotateY(_tilt.dy),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: 224,
          height: 352,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: glow.withValues(alpha: 0.42),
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
                              child: Image.asset(
                                'assets/images/student_id_portrait.jpg',
                                fit: BoxFit.cover,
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
                  child: CustomPaint(painter: _PvcFinishOverlayPainter()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return card;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -48,
          top: -48,
          right: -48,
          bottom: -48,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(painter: _ExpandingGlow(glow, _wave)),
            ),
          ),
        ),
        card,
      ],
    );
  }
}

/// Two soft wave fronts leave the center in succession. The card's own
/// shadow supplies the steady halo between waves and in reduced motion.
class _ExpandingGlow extends CustomPainter {
  _ExpandingGlow(this.color, this.wave) : super(repaint: wave);

  final Color color;
  final Animation<double> wave;

  @override
  void paint(Canvas canvas, Size size) {
    const margin = 48.0;
    final card = Rect.fromLTWH(
      margin,
      margin,
      size.width - 2 * margin,
      size.height - 2 * margin,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);

    for (final delay in [0.0, .46]) {
      final phase = (wave.value + delay) % 1;
      final extent = -25 + phase * 57;
      final strength = math.sin(math.pi * phase);
      paint.color = color.withValues(alpha: .53 * strength * strength);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          card.inflate(extent),
          Radius.circular(math.max(5, 14 + extent)),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ExpandingGlow oldDelegate) => oldDelegate.color != color;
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
  @override
  void paint(Canvas canvas, Size size) {
    final sheen = Paint()
      ..shader = const LinearGradient(
        begin: Alignment(-0.9, -1.0),
        end: Alignment(0.85, 0.9),
        colors: [
          Color(0x28FFFFFF),
          Color(0x0DFFFFFF),
          Color(0x00FFFFFF),
          Color(0x1EFFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: [0.0, 0.24, 0.45, 0.64, 1.0],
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
