import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/player_model.dart';
import '../models/tournament_model.dart';
import '../services/contact_launcher_service.dart';
import 'cricket_jersey_widget.dart';
import 'player_id_card_dialog.dart';

class PlayerDetailDialog extends StatelessWidget {
  final Player player;
  final int? slNo;
  final TournamentInfo? tournament;
  final bool isAdmin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const PlayerDetailDialog({
    super.key,
    required this.player,
    this.slNo,
    this.tournament,
    this.isAdmin = true,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoryColor = player.category.color;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Banner with Jersey & Category
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      categoryColor.shade800,
                      categoryColor.shade900,
                    ],
                  ),
                ),
                child: Column(
                  children: [
                    // Close button top right
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white70),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),

                    // Cricket Jersey Graphic
                    CricketJerseyWidget(
                      playerName: player.name,
                      jerseyNumber: player.jerseyNumber,
                      category: player.category,
                      width: 170,
                      height: 200,
                    ),
                    const SizedBox(height: 12),

                    if (slNo != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFD700),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'SL NO. #${slNo.toString().padLeft(2, '0')}',
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // Player Name in Dialog
                    Text(
                      player.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Category Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(player.category.icon, style: const TextStyle(fontSize: 14)),
                          const SizedBox(width: 6),
                          Text(
                            player.category.label.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Details Body
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    // Photo & Basic Info
                    if (player.photoBase64 != null && player.photoBase64!.isNotEmpty) ...[
                      Center(
                        child: _buildPhotoWidget(context, player.photoBase64!),
                      ),
                      const SizedBox(height: 16),
                    ],

                    _buildInfoTile(
                      icon: Icons.location_on_outlined,
                      label: 'Place / Hometown',
                      value: player.place,
                      color: Colors.teal,
                    ),
                    const Divider(height: 16),

                    _buildInfoTile(
                      icon: Icons.phone_outlined,
                      label: 'Phone Number',
                      value: '+91 ${player.phoneNumber}',
                      color: Colors.green,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chat_rounded, color: Color(0xFF25D366), size: 22),
                            tooltip: 'Chat on WhatsApp',
                            onPressed: () {
                              final msg = tournament != null && slNo != null
                                  ? ContactLauncherService.formatRegistrationWhatsAppMessage(
                                      player: player,
                                      slNo: slNo!,
                                      tournament: tournament!,
                                    )
                                  : 'Hello ${player.name}!';
                              ContactLauncherService.launchWhatsApp(
                                context: context,
                                phoneNumber: player.phoneNumber,
                                message: msg,
                              );
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.call_rounded, color: Color(0xFF0F5A38), size: 22),
                            tooltip: 'Call Player',
                            onPressed: () {
                              ContactLauncherService.launchPhoneCall(
                                context: context,
                                phoneNumber: player.phoneNumber,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 16),

                    _buildInfoTile(
                      icon: Icons.shield_outlined,
                      label: 'Club / Academy',
                      value: (player.club != null && player.club!.trim().isNotEmpty)
                          ? player.club!
                          : 'Independent / No Club Listed',
                      color: Colors.indigo,
                    ),
                    const Divider(height: 16),

                    _buildInfoTile(
                      icon: Icons.checkroom_outlined,
                      label: 'Jersey Size',
                      value: '${player.jerseySize.label} (${player.jerseySize.shortCode})',
                      color: Colors.purple,
                    ),
                    const Divider(height: 16),

                    _buildInfoTile(
                      icon: Icons.pin_outlined,
                      label: 'Jersey Number',
                      value: player.jerseyNumber.trim().isNotEmpty
                          ? '#${player.jerseyNumber.trim()}'
                          : 'Not assigned',
                      color: Colors.deepOrange,
                    ),

                    if (player.battingStyle != null && player.battingStyle!.isNotEmpty) ...[
                      const Divider(height: 16),
                      _buildInfoTile(
                        icon: Icons.sports_cricket_outlined,
                        label: 'Batting Style',
                        value: player.battingStyle!,
                        color: Colors.amber,
                      ),
                    ],

                    if (player.bowlingStyle != null && player.bowlingStyle!.isNotEmpty) ...[
                      const Divider(height: 16),
                      _buildInfoTile(
                        icon: Icons.sports_baseball_outlined,
                        label: 'Bowling Style',
                        value: player.bowlingStyle!,
                        color: Colors.deepOrange,
                      ),
                    ],

                    const SizedBox(height: 20),

                    // View Official Player Pass / ID Card button
                    if (tournament != null && slNo != null) ...[
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF0F5A38),
                          side: const BorderSide(color: Color(0xFF0F5A38), width: 1.5),
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.badge_outlined, size: 20),
                        label: const Text('View Official Player ID Pass', style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () {
                          Navigator.of(context).pop();
                          showDialog(
                            context: context,
                            builder: (ctx) => PlayerIdCardDialog(
                              player: player,
                              slNo: slNo!,
                              tournament: tournament!,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Actions
                    if (isAdmin) ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red.shade700,
                                side: BorderSide(color: Colors.red.shade300),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.delete_outline, size: 18),
                              label: const Text('Delete'),
                              onPressed: () {
                                Navigator.of(context).pop();
                                onDelete();
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: theme.colorScheme.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Edit Details'),
                              onPressed: () {
                                Navigator.of(context).pop();
                                onEdit();
                              },
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(42),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoWidget(BuildContext context, String base64) {
    try {
      final Uint8List bytes = base64Decode(base64);
      return GestureDetector(
        onTap: () {
          showDialog(
            context: context,
            builder: (ctx) => Dialog(
              backgroundColor: Colors.black,
              insetPadding: EdgeInsets.zero,
              child: Stack(
                children: [
                  Center(
                    child: InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.0,
                      child: Image.memory(bytes, fit: BoxFit.contain),
                    ),
                  ),
                  Positioned(
                    top: 40,
                    right: 20,
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.white, size: 28),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFFD700), width: 3.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
                image: DecorationImage(
                  image: MemoryImage(bytes),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Color(0xFFFFD700),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.zoom_in, color: Colors.black, size: 16),
            ),
          ],
        ),
      );
    } catch (e) {
      return const SizedBox.shrink();
    }
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String label,
    required String value,
    required MaterialColor color,
    Widget? trailing,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.shade50,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: color.shade700),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }
}

