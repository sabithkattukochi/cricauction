import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/tournament_model.dart';
import '../screens/tournament_settings_screen.dart';
import '../services/player_storage_service.dart';

class TournamentBannerWidget extends StatelessWidget {
  final PlayerStorageService storage;

  const TournamentBannerWidget({super.key, required this.storage});

  String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final TournamentInfo tournament = storage.tournament;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F5A38), // Stadium Deep Green
            Color(0xFF07301E),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F5A38).withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Tournament Logo / Emblem
          _buildLogoWidget(tournament.logoBase64),
          const SizedBox(width: 14),

          // Tournament Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tournament Name
                Text(
                  tournament.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 6),

                // Venue
                Row(
                  children: [
                    const Icon(Icons.stadium_outlined, size: 14, color: Color(0xFFFFD700)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        tournament.venue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Dates Pill
                Row(
                  children: [
                    const Icon(Icons.event_outlined, size: 14, color: Colors.tealAccent),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${_formatDate(tournament.startDate)} - ${_formatDate(tournament.endDate)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.tealAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Edit Tournament Button
          IconButton(
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(8),
            ),
            icon: const Icon(Icons.edit_note_rounded, size: 22),
            tooltip: 'Update Tournament Info & Logo',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (ctx) => TournamentSettingsScreen(storage: storage),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLogoWidget(String? base64String) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(base64String);
        return Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
            image: DecorationImage(
              image: MemoryImage(bytes),
              fit: BoxFit.cover,
            ),
          ),
        );
      } catch (e) {
        debugPrint('Banner logo error: $e');
      }
    }

    // Default Cricket Trophy Crest
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFFFD700).withValues(alpha: 0.18),
        border: Border.all(color: const Color(0xFFFFD700), width: 2),
      ),
      child: const Center(
        child: Icon(
          Icons.emoji_events_rounded,
          color: Color(0xFFFFD700),
          size: 30,
        ),
      ),
    );
  }
}

