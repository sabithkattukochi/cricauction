import 'package:flutter/material.dart';
import '../models/player_model.dart';

class CricketJerseyWidget extends StatelessWidget {
  final String playerName;
  final String jerseyNumber;
  final PlayingCategory category;
  final double width;
  final double height;
  final bool isInteractive;

  const CricketJerseyWidget({
    super.key,
    required this.playerName,
    required this.jerseyNumber,
    required this.category,
    this.width = 220,
    this.height = 260,
    this.isInteractive = false,
  });

  @override
  Widget build(BuildContext context) {
    // Theme colors based on category
    final (primaryColor, accentColor, stripeColor) = _getColorsForCategory(category);
    final displayName = playerName.trim().isEmpty ? 'PLAYER' : playerName.trim().toUpperCase();
    final displayNumber = jerseyNumber.trim().isEmpty ? '00' : jerseyNumber.trim();

    return Center(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: primaryColor.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipPath(
          clipper: JerseyClipper(),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  primaryColor.shade700,
                  primaryColor.shade900,
                ],
              ),
            ),
            child: Stack(
              children: [
                // Jersey Texture Stripes
                Positioned.fill(
                  child: CustomPaint(
                    painter: JerseyPatternPainter(
                      stripeColor: stripeColor.withValues(alpha: 0.18),
                      accentColor: accentColor,
                    ),
                  ),
                ),

                // Collar detail
                Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    width: width * 0.42,
                    height: height * 0.14,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(20),
                        bottomRight: Radius.circular(20),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Container(
                        width: width * 0.24,
                        height: height * 0.08,
                        decoration: BoxDecoration(
                          color: primaryColor.shade900,
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(14),
                            bottomRight: Radius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Tournament Crest / Icon on upper chest
                Positioned(
                  top: height * 0.18,
                  left: width * 0.18,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: accentColor.withValues(alpha: 0.6), width: 1),
                    ),
                    child: Icon(
                      category.materialIcon,
                      color: accentColor,
                      size: width * 0.07,
                    ),
                  ),
                ),

                // Brand / League logo on right chest
                Positioned(
                  top: height * 0.18,
                  right: width * 0.18,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sports_cricket_rounded,
                        color: accentColor.withValues(alpha: 0.8),
                        size: width * 0.08,
                      ),
                    ],
                  ),
                ),

                // Content (Name and Number)
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: width * 0.12,
                      vertical: height * 0.26,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Player Name Arc / Banner
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              displayName,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: width * 0.085,
                                letterSpacing: 1.8,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.8),
                                    offset: const Offset(1, 1),
                                    blurRadius: 3,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Jersey Number
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: Text(
                              displayNumber,
                              style: TextStyle(
                                color: accentColor,
                                fontWeight: FontWeight.w900,
                                fontSize: width * 0.38,
                                height: 0.95,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    offset: const Offset(2, 3),
                                    blurRadius: 4,
                                  ),
                                  Shadow(
                                    color: Colors.white.withValues(alpha: 0.3),
                                    offset: const Offset(-1, -1),
                                    blurRadius: 1,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Role Tag at Bottom of Jersey
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(
                            color: accentColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            category.label.toUpperCase(),
                            style: TextStyle(
                              color: primaryColor.shade900,
                              fontSize: width * 0.05,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  (MaterialColor, Color, Color) _getColorsForCategory(PlayingCategory category) {
    switch (category) {
      case PlayingCategory.batter:
        return (Colors.teal, const Color(0xFFFFD700), Colors.tealAccent);
      case PlayingCategory.bowler:
        return (Colors.deepOrange, const Color(0xFFFFE57F), Colors.orangeAccent);
      case PlayingCategory.allrounder:
        return (Colors.indigo, const Color(0xFF00E5FF), Colors.indigoAccent);
      case PlayingCategory.wk:
        return (Colors.amber, const Color(0xFF1A237E), Colors.yellowAccent);
      case PlayingCategory.fielder:
        return (Colors.blueGrey, const Color(0xFF69F0AE), Colors.cyanAccent);
    }
  }
}

class JerseyClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;

    // Start at top neck left
    path.moveTo(w * 0.32, 0);
    // Neck cut curve
    path.quadraticBezierTo(w * 0.5, h * 0.08, w * 0.68, 0);

    // Right shoulder
    path.lineTo(w * 0.88, h * 0.08);

    // Right sleeve outer edge
    path.lineTo(w, h * 0.28);
    // Right sleeve bottom
    path.lineTo(w * 0.82, h * 0.35);
    // Right underarm
    path.lineTo(w * 0.78, h * 0.28);

    // Right body side
    path.lineTo(w * 0.82, h);

    // Bottom hem
    path.quadraticBezierTo(w * 0.5, h * 0.96, w * 0.18, h);

    // Left body side
    path.lineTo(w * 0.22, h * 0.28);

    // Left underarm
    path.lineTo(w * 0.18, h * 0.35);
    // Left sleeve outer edge
    path.lineTo(0, h * 0.28);

    // Left shoulder
    path.lineTo(w * 0.12, h * 0.08);
    path.close();

    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class JerseyPatternPainter extends CustomPainter {
  final Color stripeColor;
  final Color accentColor;

  JerseyPatternPainter({
    required this.stripeColor,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = stripeColor
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    // Diagonal subtle sport lines
    for (double i = -size.height; i < size.width + size.height; i += 32) {
      canvas.drawLine(
        Offset(i, 0),
        Offset(i + size.height * 0.7, size.height),
        paint,
      );
    }

    // Side mesh panels
    final sidePaint = Paint()
      ..color = accentColor.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;

    canvas.drawRect(Rect.fromLTWH(0, size.height * 0.3, size.width * 0.12, size.height * 0.7), sidePaint);
    canvas.drawRect(Rect.fromLTWH(size.width * 0.88, size.height * 0.3, size.width * 0.12, size.height * 0.7), sidePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldPainter) => false;
}

