import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'url_opener.dart';
import '../models/player_model.dart';
import '../models/tournament_model.dart';

class ContactLauncherService {
  /// Opens WhatsApp chat with prefilled message.
  static void launchWhatsApp({
    required BuildContext context,
    required String phoneNumber,
    String? message,
  }) {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    final fullNumber = cleanPhone.length == 10 ? '91$cleanPhone' : cleanPhone;
    final encodedMsg = message != null ? Uri.encodeComponent(message) : '';
    final url = 'https://wa.me/$fullNumber${encodedMsg.isNotEmpty ? '?text=$encodedMsg' : ''}';

    if (kIsWeb) {
      openUrl(url, target: '_blank');
    }

    // Also copy to clipboard for convenience
    Clipboard.setData(ClipboardData(text: message ?? url));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.chat_bubble_outline_rounded, color: Colors.tealAccent, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text('Opening WhatsApp for +$fullNumber...')),
          ],
        ),
        backgroundColor: const Color(0xFF0F5A38),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Initiates a telephone call.
  static void launchPhoneCall({
    required BuildContext context,
    required String phoneNumber,
  }) {
    final cleanPhone = phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    final url = 'tel:$cleanPhone';

    if (kIsWeb) {
      openUrl(url, target: '_self');
    }

    Clipboard.setData(ClipboardData(text: cleanPhone));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.phone_in_talk_rounded, color: Colors.tealAccent, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text('Dialing $cleanPhone (copied to clipboard)')),
          ],
        ),
        backgroundColor: const Color(0xFF0F5A38),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Builds a formatted registration confirmation message for WhatsApp.
  static String formatRegistrationWhatsAppMessage({
    required Player player,
    required int slNo,
    required TournamentInfo tournament,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('🏏 *${tournament.name.toUpperCase()}*');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('Hello *${player.name}*! 👋');
    buffer.writeln('Your official player registration has been recorded successfully.');
    buffer.writeln('');
    buffer.writeln('📋 *SL NO:* #${slNo.toString().padLeft(2, '0')}');
    buffer.writeln('👤 *Role:* ${player.category.label} (${player.category.shortCode})');
    buffer.writeln('📍 *Hometown:* ${player.place}');
    if (player.jerseyNumber.isNotEmpty) {
      buffer.writeln('👕 *Jersey:* #${player.jerseyNumber} [Size: ${player.jerseySize.shortCode}]');
    }
    if (player.club != null && player.club!.isNotEmpty) {
      buffer.writeln('🛡️ *Club:* ${player.club}');
    }
    buffer.writeln('🏟️ *Venue:* ${tournament.venue}');
    if (tournament.registrationFee > 0) {
      buffer.writeln('💰 *Entry Fee:* ₹${tournament.registrationFee.toInt()}');
    }
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('Please save your Sl No. for auction accreditation & kit collection.');
    if (tournament.organizer != null && tournament.organizer!.isNotEmpty) {
      buffer.writeln('Organized by: ${tournament.organizer}');
    }
    return buffer.toString();
  }
}
