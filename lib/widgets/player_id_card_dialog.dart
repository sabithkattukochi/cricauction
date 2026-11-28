import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/player_model.dart';
import '../models/tournament_model.dart';
import '../services/contact_launcher_service.dart';

class PlayerIdCardDialog extends StatelessWidget {
  final Player player;
  final int slNo;
  final TournamentInfo tournament;

  const PlayerIdCardDialog({
    super.key,
    required this.player,
    required this.slNo,
    required this.tournament,
  });

  @override
  Widget build(BuildContext context) {
    final categoryColor = player.category.color;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Center(
        child: Container(
          width: 320,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Container(
              color: Colors.white,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Lanyard Hole Notch
                  Container(
                    width: double.infinity,
                    color: const Color(0xFF0F5A38),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: Container(
                        width: 48,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),

                  // Card Header: Tournament Logo & Name
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    color: const Color(0xFF0F5A38),
                    child: Row(
                      children: [
                        _buildLogoThumb(tournament.logoBase64),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tournament.name.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'OFFICIAL PLAYER PASS',
                                style: TextStyle(
                                  color: const Color(0xFFFFD700),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 9,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Player Portrait
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    color: Colors.grey.shade50,
                    child: Column(
                      children: [
                        _buildPlayerPortrait(player),
                        const SizedBox(height: 12),
                        // Player Name
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            player.name.toUpperCase(),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),

                        // Sl No Badge & Category Badge
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F5A38),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'SL NO. #${slNo.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: categoryColor.shade100,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: categoryColor.shade300),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(player.category.icon, style: const TextStyle(fontSize: 12)),
                                  const SizedBox(width: 4),
                                  Text(
                                    player.category.label.toUpperCase(),
                                    style: TextStyle(
                                      color: categoryColor.shade900,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Details Grid
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _buildDetailCell(
                                label: 'JERSEY NO.',
                                value: '#${player.jerseyNumber}',
                                highlight: true,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildDetailCell(
                                label: 'JERSEY SIZE',
                                value: player.jerseySize.label,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _buildDetailCell(
                                label: 'HOMETOWN',
                                value: player.place,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildDetailCell(
                                label: 'CLUB / TEAM',
                                value: (player.club != null && player.club!.isNotEmpty)
                                    ? player.club!
                                    : 'Independent',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Fake Barcode / Security Strip
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Column(
                            children: [
                              CustomPaint(
                                size: const Size(double.infinity, 24),
                                painter: BarcodePainter(),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'TOURNAMENT-ID: ${player.id.toUpperCase()}',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 8,
                                  color: Colors.grey.shade600,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Contact Player action bar
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    color: Colors.grey.shade50,
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF25D366),
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.chat_rounded, size: 14),
                            label: const Text('WhatsApp', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            onPressed: () {
                              final msg = ContactLauncherService.formatRegistrationWhatsAppMessage(
                                player: player,
                                slNo: slNo,
                                tournament: tournament,
                              );
                              ContactLauncherService.launchWhatsApp(
                                context: context,
                                phoneNumber: player.phoneNumber,
                                message: msg,
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0F5A38),
                              side: const BorderSide(color: Color(0xFF0F5A38)),
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.call_rounded, size: 14),
                            label: const Text('Call', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            onPressed: () {
                              ContactLauncherService.launchPhoneCall(
                                context: context,
                                phoneNumber: player.phoneNumber,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Close button
                  Container(
                    width: double.infinity,
                    color: Colors.grey.shade100,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close ID Pass', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerPortrait(Player player) {
    if (player.photoBase64 != null && player.photoBase64!.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(player.photoBase64!);
        return Container(
          width: 90,
          height: 90,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
            image: DecorationImage(
              image: MemoryImage(bytes),
              fit: BoxFit.cover,
            ),
          ),
        );
      } catch (e) {
        debugPrint('ID photo error: $e');
      }
    }

    return Container(
      width: 90,
      height: 90,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [player.category.color.shade400, player.category.color.shade800],
        ),
        border: Border.all(color: const Color(0xFFFFD700), width: 3),
      ),
      child: Center(
        child: Text(
          player.name.isNotEmpty ? player.name[0].toUpperCase() : 'C',
          style: const TextStyle(fontSize: 34, color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildLogoThumb(String? base64String) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(base64String);
        return Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
            image: DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
          ),
        );
      } catch (e) {
        debugPrint('Logo error: $e');
      }
    }
    return const Icon(Icons.emoji_events, color: Color(0xFFFFD700), size: 28);
  }

  Widget _buildDetailCell({
    required String label,
    required String value,
    bool highlight = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFF0F5A38).withValues(alpha: 0.08) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlight ? const Color(0xFF0F5A38).withValues(alpha: 0.3) : Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: highlight ? const Color(0xFF0F5A38) : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}

class BarcodePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black87
      ..strokeWidth = 2;

    final widths = [2.0, 1.0, 3.0, 1.0, 4.0, 2.0, 1.0, 3.0, 2.0, 4.0, 1.0, 2.0, 3.0, 1.0, 2.0, 4.0, 2.0, 1.0, 3.0, 2.0];
    double x = 4.0;
    int idx = 0;
    while (x < size.width - 6) {
      final w = widths[idx % widths.length];
      paint.strokeWidth = w;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      x += w + 2.5;
      idx++;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldPainter) => false;
}

