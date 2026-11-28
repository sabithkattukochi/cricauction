import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/auction_display_settings.dart';
import '../models/player_model.dart';
import '../models/team_auction_model.dart';
import '../services/player_storage_service.dart';
import '../widgets/admin_login_dialog.dart';
import '../widgets/cloud_sync_dialog.dart';
import '../widgets/cricket_jersey_widget.dart';
import '../widgets/team_management_dialog.dart';
import 'team_squads_screen.dart';

enum WheelLabelStyle {
  slNoAndName('Sl No + Name', '#01 Sanju'),
  fullName('Full Name', 'Sanju Samson'),
  slNoAndJersey('Sl No + Jersey', '#01 (#9)'),
  roleAndName('Role + Name', 'BAT • Sanju');

  final String label;
  final String example;
  const WheelLabelStyle(this.label, this.example);
}

class AuctionWheelScreen extends StatefulWidget {
  final PlayerStorageService storage;
  final bool isSpectator;

  const AuctionWheelScreen({
    super.key,
    required this.storage,
    this.isSpectator = false,
  });

  @override
  State<AuctionWheelScreen> createState() => _AuctionWheelScreenState();
}

class _AuctionWheelScreenState extends State<AuctionWheelScreen> with SingleTickerProviderStateMixin {
  late AnimationController _spinController;
  late Animation<double> _spinAnimation;

  double _currentAngle = 0.0;
  bool _isSpinning = false;
  Player? _lastSelectedPlayer;

  PlayingCategory? _filterCategory;
  String? _filterPlace;
  double _spinDurationSeconds = 4.8;
  WheelLabelStyle _wheelLabelStyle = WheelLabelStyle.slNoAndName;
  final ImagePicker _picker = ImagePicker();

  List<Player> _getActivePool() {
    var pool = widget.storage.getAvailableAuctionPlayers(category: _filterCategory);
    if (_filterPlace != null && _filterPlace!.trim().isNotEmpty) {
      pool = pool.where((p) => p.place.trim().toLowerCase() == _filterPlace!.trim().toLowerCase()).toList();
    }
    return pool;
  }

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (_spinDurationSeconds * 1000).toInt()),
    );
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  void _spinTheWheel() {
    if (widget.isSpectator) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Spectator Mode: Spinning is disabled. Only the tournament administrator can spin the wheel.'),
          backgroundColor: Colors.blueGrey,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final availablePlayers = _getActivePool();

    if (availablePlayers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No players available in this pool! Check settings or pool filters.'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_isSpinning) return;

    setState(() {
      _isSpinning = true;
    });

    HapticFeedback.mediumImpact();

    // Dynamically set duration based on user custom spinning time
    _spinController.duration = Duration(milliseconds: (_spinDurationSeconds * 1000).toInt());

    final random = math.Random();
    final targetIndex = random.nextInt(availablePlayers.length);
    final sectorAngle = (2 * math.pi) / availablePlayers.length;

    // Mathematical Alignment:
    // Slice i center = (i + 0.5) * sectorAngle.
    // Pointer is at the top (-pi/2).
    final midAngle = (targetIndex + 0.5) * sectorAngle;
    final targetAngle = (2 * math.pi) - ((midAngle + (math.pi / 2)) % (2 * math.pi));

    final currentNormalized = _currentAngle % (2 * math.pi);
    double delta = targetAngle - currentNormalized;
    if (delta < 0) {
      delta += 2 * math.pi;
    }

    final spins = 6 + random.nextInt(3); // 6 to 8 full spins
    final endAngle = _currentAngle + (spins * 2 * math.pi) + delta;

    _spinAnimation = Tween<double>(begin: _currentAngle, end: endAngle).animate(
      CurvedAnimation(
        parent: _spinController,
        curve: Curves.easeOutCubic,
      ),
    );

    _spinController.reset();
    _spinController.forward().then((_) {
      setState(() {
        _isSpinning = false;
        _currentAngle = endAngle % (2 * math.pi);
        _lastSelectedPlayer = availablePlayers[targetIndex];
      });

      HapticFeedback.heavyImpact();
      _showSpinResultSpotlightDialog(availablePlayers[targetIndex]);
    });
  }

  // --- TOURNAMENT LOGO AVATAR HELPER ---
  Widget _buildTournamentLogoAvatar(String? base64String, {double size = 36}) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final bytes = base64Decode(base64String);
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
            image: DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
          ),
        );
      } catch (_) {}
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0F5A38),
        border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
      ),
      child: Icon(Icons.sports_cricket_rounded, size: size * 0.55, color: const Color(0xFFFFD700)),
    );
  }

  // --- FULL SCREEN PLAYER PROFILE VIEW (ZOOMABLE & IMAGE AT LEAST HALF OF THE SCREEN) ---
  void _showFullScreenPlayerProfile(Player player) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => _FullScreenPlayerProfileView(
          player: player,
          storage: widget.storage,
          isSpectator: widget.isSpectator,
          onStartBidding: () {
            Navigator.of(ctx).pop();
            _showAuctionBiddingDialog(player);
          },
          onShowPhoto: (b64, name) {
            _showFullScreenPhoto(b64, name);
          },
        ),
      ),
    );
  }

  // --- FULL SCREEN PHOTO VIEWER ---
  void _showFullScreenPhoto(String base64String, String name) {
    try {
      final Uint8List bytes = base64Decode(base64String);
      showDialog(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  panEnabled: true,
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
              ),
              Positioned(
                top: 40,
                left: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                  child: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
    } catch (e) {
      debugPrint('Error showing full screen photo: $e');
    }
  }

  // --- SPOTLIGHT CELEBRATION MODAL AFTER SPIN OR MANUAL SELECTION ---
  void _showSpinResultSpotlightDialog(Player player) {
    final slNo = widget.storage.getPlayerSlNo(player);

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => ListenableBuilder(
        listenable: widget.storage,
        builder: (dialogCtx, _) {
          final displaySettings = widget.storage.displaySettings;

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 480),
              decoration: BoxDecoration(
                color: const Color(0xFF062316),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFFFD700), width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.6),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(22),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top Tag & Customize Button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD700),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.stars_rounded, size: 16, color: Colors.black),
                              SizedBox(width: 6),
                              Text(
                                'PLAYER ON AUCTION BLOCK',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.tune_rounded, color: Color(0xFFFFD700), size: 20),
                          tooltip: 'Customize Revealed Fields',
                          onPressed: _showDisplaySettingsSheet,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Tournament Branding Header (Name & Logo After Spin)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          _buildTournamentLogoAvatar(widget.storage.tournament.logoBase64, size: 36),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  widget.storage.tournament.name.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFFFD700),
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                Text(
                                  '${widget.storage.tournament.venue} • Official Live Auction',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                // Player Photo with tap-to-zoom (Conditional)
                if (displaySettings.showPhoto) ...[
                  GestureDetector(
                    onTap: () {
                      if (player.photoBase64 != null && player.photoBase64!.isNotEmpty) {
                        _showFullScreenPhoto(player.photoBase64!, player.name);
                      }
                    },
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        _buildPortrait(player, size: 120, borderWidth: 3.5),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFD700),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.zoom_in, size: 16, color: Colors.black),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Serial Number (Conditional)
                if (displaySettings.showSlNo) ...[
                  Text(
                    'SL NO. #${slNo.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      color: Color(0xFFFFD700),
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],

                // Name (Conditional)
                if (displaySettings.showName) ...[
                  Text(
                    player.name.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                // Category & Details Chips (Strictly Respects displaySettings)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (displaySettings.showCategory)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: player.category.color.shade800,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(player.category.icon, style: const TextStyle(fontSize: 14)),
                            const SizedBox(width: 4),
                            Text(
                              player.category.label.toUpperCase(),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    if (displaySettings.showPlace && player.place.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_on_outlined, size: 14, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              player.place,
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    if (displaySettings.showJerseyNumber && player.jerseyNumber.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'KIT #${player.jerseyNumber}',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    if (displaySettings.showJerseySize)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.checkroom_outlined, size: 14, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              'Size: ${player.jerseySize.label}',
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    if (displaySettings.showClub && player.club != null && player.club!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.shield_outlined, size: 14, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              player.club!,
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    if (displaySettings.showPhoneNumber && player.phoneNumber.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.phone_outlined, size: 14, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              player.phoneNumber,
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 22),

                // Action 1: View Full Screen Profile & Photo
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD700),
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.fullscreen_rounded, size: 22),
                  label: const Text(
                    'VIEW FULL SCREEN PROFILE & PHOTO',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.5),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _showFullScreenPlayerProfile(player);
                  },
                ),
                const SizedBox(height: 10),

                // Action 2: Open Live Bidding Console
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F5A38),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: Color(0xFFFFD700), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.gavel_rounded, size: 20),
                  label: const Text(
                    'START AUCTION BIDDING',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.5),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _showAuctionBiddingDialog(player);
                  },
                ),
                const SizedBox(height: 10),

                // Secondary row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: Colors.deepOrangeAccent),
                      icon: const Icon(Icons.block, size: 16),
                      label: const Text('Mark as Unsold'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        widget.storage.markPlayerUnsold(player.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('${player.name} marked as UNSOLD.')),
                        );
                      },
                    ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Colors.white70),
                      child: const Text('Close'),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  ),
);
  }

  // --- MANUAL PLAYER SELECTION MODAL ---
  void _showManualPlayerSelectionSheet() {
    if (widget.isSpectator) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _ManualPlayerSelectionModal(
          storage: widget.storage,
          onPlayerSelected: (Player selectedPlayer) {
            Navigator.of(ctx).pop();
            _onPlayerSelectedManually(selectedPlayer);
          },
        );
      },
    );
  }

  void _onPlayerSelectedManually(Player player) async {
    if (widget.isSpectator) return;
    // If player was unselected / excluded, include them back to pool
    if (widget.storage.isPlayerExcludedFromAuction(player.id)) {
      await widget.storage.setPlayerAuctionInclusion(player.id, true);
    }
    // If player was in unsold, re-enter them to pool
    if (widget.storage.isPlayerUnsold(player.id)) {
      await widget.storage.reEnterPlayerToPool(player.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${player.name} re-entered the auction pool!'),
            backgroundColor: Colors.teal,
          ),
        );
      }
    }

    setState(() {
      _lastSelectedPlayer = player;
    });

    // If this player is in the active pool, rotate the wheel to align with them!
    final pool = _getActivePool();
    final targetIndex = pool.indexWhere((p) => p.id == player.id);
    if (targetIndex != -1) {
      final sectorAngle = (2 * math.pi) / pool.length;
      final midAngle = (targetIndex + 0.5) * sectorAngle;
      final targetAngle = (2 * math.pi) - ((midAngle + (math.pi / 2)) % (2 * math.pi));
      setState(() {
        _currentAngle = targetAngle % (2 * math.pi);
      });
    }

    HapticFeedback.mediumImpact();
    _showSpinResultSpotlightDialog(player);
  }

  // --- AUCTION BIDDING DIALOG ---
  void _showAuctionBiddingDialog(Player player) {
    if (widget.isSpectator) return;
    final slNo = widget.storage.getPlayerSlNo(player);
    final teams = widget.storage.teams;

    String? selectedTeamId = teams.isNotEmpty ? teams.first.id : null;
    final priceController = TextEditingController(text: '1000');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final currentTeam = teams.firstWhere(
            (t) => t.id == selectedTeamId,
            orElse: () => teams.isNotEmpty ? teams.first : AuctionTeam(id: 'dummy', name: 'No Team'),
          );

          final enteredPrice = double.tryParse(priceController.text.trim()) ?? 0.0;
          final maxAllowed = currentTeam.maxBidAllowed;
          final hasSlots = currentTeam.slotsRemaining > 0;
          final isBidValid = enteredPrice > 0 && enteredPrice <= maxAllowed && hasSlots;

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Top Bar with Fullscreen Button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD700),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.gavel_rounded, size: 14, color: Colors.black87),
                              SizedBox(width: 4),
                              Text(
                                'LIVE AUCTION BIDDING',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0F5A38),
                            side: const BorderSide(color: Color(0xFF0F5A38)),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.fullscreen, size: 16),
                          label: const Text('Full Profile & Photo'),
                          onPressed: () {
                            _showFullScreenPlayerProfile(player);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Player Card
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            if (player.photoBase64 != null && player.photoBase64!.isNotEmpty) {
                              _showFullScreenPhoto(player.photoBase64!, player.name);
                            }
                          },
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              _buildPortrait(player, size: 68),
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(color: Color(0xFFFFD700), shape: BoxShape.circle),
                                child: const Icon(Icons.zoom_in, size: 12, color: Colors.black),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SL NO. #${slNo.toString().padLeft(2, '0')} • JERSEY #${player.jerseyNumber}',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
                              ),
                              Text(
                                player.name,
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: player.category.color.shade100,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(player.category.icon, style: const TextStyle(fontSize: 12)),
                                        const SizedBox(width: 4),
                                        Text(
                                          player.category.label,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: player.category.color.shade900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${player.place}${player.club != null && player.club!.isNotEmpty ? ' (${player.club})' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Team Selector Dropdown (with Team Logo!)
                    const Text('Select Bidding Team *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: selectedTeamId,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.shield_outlined, color: Color(0xFF0F5A38)),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: teams.map((team) {
                        return DropdownMenuItem(
                          value: team.id,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildTeamThumb(team.logoBase64, size: 22),
                              const SizedBox(width: 8),
                              Text('${team.name} (Slots: ${team.slotsRemaining}/${team.requiredPlayers})'),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setModalState(() {
                          selectedTeamId = val;
                        });
                      },
                    ),
                    const SizedBox(height: 12),

                    // Team Financial & Max Bid Tracker Card
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  _buildTeamThumb(currentTeam.logoBase64, size: 20),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${currentTeam.name} Purse:',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: hasSlots ? Colors.teal.shade50 : Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  hasSlots ? '${currentTeam.slotsRemaining} Slots Left' : 'Squad Full!',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: hasSlots ? Colors.teal.shade800 : Colors.red,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _buildPurseMiniCell('TOTAL PURSE', '₹${currentTeam.totalPurse.toInt()}'),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildPurseMiniCell('SPENT', '₹${currentTeam.totalSpent.toInt()}'),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildPurseMiniCell('BALANCE', '₹${currentTeam.balance.toInt()}', isHighlight: true),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Maximum Bid Calculation Box
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD700).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFFFD700)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.verified_outlined, size: 20, color: Color(0xFFD48B00)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'MAXIMUM BID ALLOWED FOR THIS PLAYER:',
                                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black87),
                                      ),
                                      Text(
                                        '₹${maxAllowed.toInt()} (Reserves ₹${((currentTeam.slotsRemaining - 1) * currentTeam.minBasePrice).toInt()} for other slots)',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF0F5A38),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Bid Price Input
                    TextField(
                      controller: priceController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) => setModalState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Winning Bid Amount (₹) *',
                        prefixIcon: const Icon(Icons.currency_rupee),
                        errorText: !hasSlots
                            ? 'Cannot bid: This team has already filled all squad slots!'
                            : enteredPrice > maxAllowed
                                ? 'Exceeds Max Allowed (₹${maxAllowed.toInt()})! Team must reserve purse for other players.'
                                : null,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Quick Bid Increment Chips
                    Row(
                      children: [
                        _buildQuickIncrementChip('+500', 500, priceController, setModalState),
                        const SizedBox(width: 6),
                        _buildQuickIncrementChip('+1K', 1000, priceController, setModalState),
                        const SizedBox(width: 6),
                        _buildQuickIncrementChip('+5K', 5000, priceController, setModalState),
                        const SizedBox(width: 6),
                        _buildQuickIncrementChip('+10K', 10000, priceController, setModalState),
                        const SizedBox(width: 6),
                        _buildQuickIncrementChip('+25K', 25000, priceController, setModalState),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Actions
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.deepOrange,
                              side: const BorderSide(color: Colors.deepOrange),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.close, size: 18),
                            label: const Text('MARK UNSOLD'),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              widget.storage.markPlayerUnsold(player.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${player.name} moved to Unsold Pool'),
                                  backgroundColor: Colors.deepOrange,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F5A38),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.check_circle_outline, size: 18),
                            label: const Text('SOLD TO TEAM!'),
                            onPressed: isBidValid && selectedTeamId != null
                                ? () async {
                                    final messenger = ScaffoldMessenger.of(context);
                                    final nav = Navigator.of(ctx);

                                    // 1. Verify amount and sold team before finalizing sale!
                                    final confirmed = await _showConfirmSaleDialog(
                                      player: player,
                                      team: currentTeam,
                                      bidPrice: enteredPrice,
                                    );
                                    if (confirmed != true) return;

                                    nav.pop();
                                    await widget.storage.sellPlayerToTeam(
                                      teamId: selectedTeamId!,
                                      player: player,
                                      bidPrice: enteredPrice,
                                    );
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('SOLD! ${player.name} bought by ${currentTeam.name} for ₹${enteredPrice.toInt()}'),
                                        backgroundColor: Colors.teal.shade800,
                                        behavior: SnackBarBehavior.floating,
                                        duration: const Duration(seconds: 8),
                                        action: SnackBarAction(
                                          label: 'UNDO',
                                          textColor: const Color(0xFFFFD700),
                                          onPressed: () async {
                                            await widget.storage.undoPlayerSale(player.id);
                                            messenger.showSnackBar(
                                              SnackBar(
                                                content: Text('Sale undone! ${player.name} returned to the auction pool.'),
                                                backgroundColor: Colors.blueGrey,
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    );
                                  }
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickIncrementChip(
    String label,
    int amount,
    TextEditingController controller,
    StateSetter setModalState,
  ) {
    return Expanded(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          side: BorderSide(color: const Color(0xFF0F5A38).withValues(alpha: 0.5)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () {
          final current = double.tryParse(controller.text.trim()) ?? 0.0;
          final next = current + amount;
          controller.text = next.toInt().toString();
          setModalState(() {});
        },
        child: Text(
          label,
          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF0F5A38)),
        ),
      ),
    );
  }

  // --- VERIFY AMOUNT AND WINNING TEAM BEFORE CONFIRMING SALE ---
  Future<bool?> _showConfirmSaleDialog({
    required Player player,
    required AuctionTeam team,
    required double bidPrice,
  }) {
    final slNo = widget.storage.getPlayerSlNo(player);

    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(
          children: [
            Icon(Icons.gavel_rounded, color: Color(0xFF0F5A38)),
            SizedBox(width: 10),
            Text('Verify & Confirm Sale', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Please verify winning team and final bid amount before completing sale:',
              style: TextStyle(color: Colors.black54, fontSize: 12.5),
            ),
            const SizedBox(height: 14),

            // Player Card Summary
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  _buildPortrait(player, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SL NO. #${slNo.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: Color(0xFF0F5A38)),
                        ),
                        Text(
                          player.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        Text(
                          '${player.category.label} • Kit #${player.jerseyNumber} • ${player.place}',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Winning Team & Amount Verification Box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0F5A38).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF0F5A38), width: 1.5),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      _buildTeamThumb(team.logoBase64, size: 28),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          team.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F5A38),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'WINNING BID',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('AMOUNT TO DEDUCT:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black87)),
                      Text(
                        '₹${bidPrice.toInt()}',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0F5A38),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Team Balance After Sale:', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      Text(
                        '₹${(team.balance - bidPrice).toInt()}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Squad Slots Remaining:', style: TextStyle(fontSize: 12, color: Colors.black54)),
                      Text(
                        '${team.slotsRemaining - 1} slots',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel / Edit', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F5A38),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.check_circle_outline, size: 18),
            label: const Text('CONFIRM SALE', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
  }

  // --- SOLD PLAYERS LIST WITH LIVE UNDO OPTION ---
  void _showSoldPlayersSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final soldList = widget.storage.getAllSoldPlayersWithTeam();
            final totalAmountSpent = soldList.fold<double>(0.0, (sum, item) => sum + item.bidAmount);
            final avgPrice = soldList.isNotEmpty ? (totalAmountSpent / soldList.length) : 0.0;

            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.check_circle, color: Color(0xFF0F5A38), size: 22),
                                const SizedBox(width: 8),
                                Text(
                                  'Sold Players (${soldList.length})',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            Text(
                              'Total Spent: ₹${totalAmountSpent.toInt()} • Avg: ₹${avgPrice.toInt()}',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1),

                  Expanded(
                    child: soldList.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.shopping_cart_outlined, size: 54, color: Colors.grey),
                                SizedBox(height: 12),
                                Text('No players sold yet.', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: soldList.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = soldList[index];
                              final p = item.player;
                              final team = item.team;
                              final bid = item.bidAmount;
                              final slNo = widget.storage.getPlayerSlNo(p);

                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: Row(
                                  children: [
                                    _buildPortrait(p, size: 48),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFFD700),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  '#${slNo.toString().padLeft(2, '0')}',
                                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 10),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  p.name,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              _buildTeamThumb(team.logoBase64, size: 16),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  '${team.name} • ${p.category.label}',
                                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '₹${bid.toInt()}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                              color: Color(0xFF0F5A38),
                                              fontSize: 15,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      children: [
                                        if (!widget.isSpectator)
                                          OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: Colors.red.shade700,
                                              side: BorderSide(color: Colors.red.shade300),
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 8),
                                            ),
                                          icon: const Icon(Icons.undo_rounded, size: 14),
                                          label: const Text('Undo', style: TextStyle(fontSize: 11)),
                                          onPressed: () async {
                                            final confirm = await showDialog<bool>(
                                              context: context,
                                              builder: (dialogCtx) => AlertDialog(
                                                title: Text('Undo sale of ${p.name}?'),
                                                content: Text(
                                                  'Are you sure you want to undo this sale? ${p.name} will be returned to the auction pool and ₹${bid.toInt()} will be refunded to ${team.name}.',
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancel')),
                                                  ElevatedButton(
                                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
                                                    onPressed: () => Navigator.of(dialogCtx).pop(true),
                                                    child: const Text('Undo Sale'),
                                                  ),
                                                ],
                                              ),
                                            );

                                            if (confirm == true) {
                                              await widget.storage.undoPlayerSale(p.id);
                                              setSheetState(() {});
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text('Sale undone! ${p.name} returned to the pool.'),
                                                    backgroundColor: Colors.blueGrey,
                                                    behavior: SnackBarBehavior.floating,
                                                  ),
                                                );
                                              }
                                            }
                                          },
                                        ),
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            visualDensity: VisualDensity.compact,
                                            padding: const EdgeInsets.symmetric(horizontal: 8),
                                          ),
                                          onPressed: () {
                                            Navigator.of(context).pop();
                                            _showFullScreenPlayerProfile(p);
                                          },
                                          child: const Text('Profile', style: TextStyle(fontSize: 11)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- UNSOLD PLAYERS LIST ---
  void _showUnsoldPlayersSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final unsoldList = widget.storage.getUnsoldPlayers();

            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.block, color: Colors.deepOrange, size: 22),
                                const SizedBox(width: 8),
                                Text(
                                  'Unsold Players (${unsoldList.length})',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            Text(
                              'Can be re-entered to pool or auctioned directly',
                              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            if (unsoldList.isNotEmpty && !widget.isSpectator)
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0F5A38),
                                  foregroundColor: Colors.white,
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(Icons.sync_rounded, size: 16),
                                label: const Text('Re-Enter All'),
                                onPressed: () async {
                                  await widget.storage.reEnterAllUnsoldToPool();
                                  setSheetState(() {});
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('All unsold players returned to the wheel pool!')),
                                    );
                                  }
                                },
                              ),
                            IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1),

                  Expanded(
                    child: unsoldList.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.celebration_outlined, size: 54, color: Colors.green),
                                SizedBox(height: 12),
                                Text('No unsold players!', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: unsoldList.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final p = unsoldList[index];
                              final slNo = widget.storage.getPlayerSlNo(p);

                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade50.withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.orange.shade200),
                                ),
                                child: Row(
                                  children: [
                                    _buildPortrait(p, size: 48),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFFD700),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  '#${slNo.toString().padLeft(2, '0')}',
                                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 10),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  p.name,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${p.category.label} • Kit #${p.jerseyNumber} • ${p.place}',
                                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        if (!widget.isSpectator) ...[
                                          OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 8),
                                            ),
                                            onPressed: () async {
                                              await widget.storage.reEnterPlayerToPool(p.id);
                                              setSheetState(() {});
                                              if (context.mounted) {
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(content: Text('${p.name} returned to the wheel pool!')),
                                                );
                                              }
                                            },
                                            child: const Text('To Wheel', style: TextStyle(fontSize: 11)),
                                          ),
                                          const SizedBox(width: 6),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: const Color(0xFF0F5A38),
                                              foregroundColor: Colors.white,
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 8),
                                            ),
                                            onPressed: () {
                                              Navigator.of(context).pop();
                                              _showAuctionBiddingDialog(p);
                                            },
                                            child: const Text('Auction', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                          ),
                                        ] else
                                          OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: const Color(0xFF0F5A38),
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            onPressed: () {
                                              Navigator.of(context).pop();
                                              _showFullScreenPlayerProfile(p);
                                            },
                                            child: const Text('Profile', style: TextStyle(fontSize: 12)),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- UNSELECTED / EXCLUDED PLAYERS LIST ---
  void _showExcludedPlayersSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final excludedList = widget.storage.getExcludedAuctionPlayers();

            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
                  ),
                  const SizedBox(height: 14),

                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.amber.shade100,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.block_rounded, color: Colors.amber.shade900, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Unselected / Excluded Players', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                Text(
                                  '${excludedList.length} players excluded from auction wheel',
                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ],
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(ctx).pop()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),

                  // Actions: Include All Back to Wheel
                  if (excludedList.isNotEmpty && !widget.isSpectator)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F5A38),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(42),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.how_to_reg_rounded, size: 18),
                        label: Text('Include All ${excludedList.length} Players into Wheel Pool', style: const TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () async {
                          await widget.storage.setAllPlayersAuctionInclusion(true);
                          setSheetState(() {});
                          setState(() {});
                        },
                      ),
                    ),

                  // List of Excluded Players
                  Expanded(
                    child: excludedList.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.check_circle_outline_rounded, size: 56, color: Colors.green.shade400),
                                const SizedBox(height: 12),
                                const Text('All registered players are currently included in the auction pool!', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                const SizedBox(height: 4),
                                const Text('You can unselect players from the Roster screen or Auction settings.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemCount: excludedList.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (c, idx) {
                              final player = excludedList[idx];
                              final slNo = widget.storage.getPlayerSlNo(player);

                              return Card(
                                elevation: 1,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: Colors.amber.shade300),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      _buildPortrait(player, size: 48),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFF0F5A38),
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    '#$slNo',
                                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    player.name,
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${player.category.label} • ${player.place} • Kit #${player.jerseyNumber}',
                                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (!widget.isSpectator)
                                        ElevatedButton.icon(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.teal.shade700,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                          icon: const Icon(Icons.add_circle_outline, size: 16),
                                          label: const Text('Include', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                          onPressed: () async {
                                            await widget.storage.setPlayerAuctionInclusion(player.id, true);
                                            setSheetState(() {});
                                            setState(() {});
                                          },
                                        )
                                      else
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: const Color(0xFF0F5A38),
                                            visualDensity: VisualDensity.compact,
                                          ),
                                          onPressed: () {
                                            Navigator.of(ctx).pop();
                                            _showFullScreenPlayerProfile(player);
                                          },
                                          child: const Text('Profile', style: TextStyle(fontSize: 12)),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- POST-SPIN DISPLAY CUSTOMIZATION SHEET ---
  void _showDisplaySettingsSheet() {
    if (widget.isSpectator) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final settings = widget.storage.displaySettings;

          return Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.visibility_outlined, color: Color(0xFF0F5A38), size: 24),
                          SizedBox(width: 8),
                          Text('Post-Spin Display Fields', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(ctx).pop()),
                    ],
                  ),
                  const Text(
                    'Choose what details appear on screen after the wheel spins and selects a player:',
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 10),

                  // Quick Action Buttons
                  Row(
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.select_all_rounded, size: 18),
                        label: const Text('Show All Fields'),
                        onPressed: () async {
                          final updated = settings.copyWith(
                            showPhoto: true,
                            showSlNo: true,
                            showName: true,
                            showCategory: true,
                            showPlace: true,
                            showJerseyNumber: true,
                            showPhoneNumber: true,
                            showClub: true,
                            showJerseySize: true,
                          );
                          await widget.storage.updateDisplaySettings(updated);
                          setSheetState(() {});
                          setState(() {});
                        },
                      ),
                      const Spacer(),
                      TextButton.icon(
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Reset Defaults'),
                        onPressed: () async {
                          await widget.storage.updateDisplaySettings(const PostSpinDisplaySettings());
                          setSheetState(() {});
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  _buildDisplayToggleTile(
                    title: 'Player Photo',
                    subtitle: 'Show high-res hero portrait & bokeh background',
                    icon: Icons.camera_alt_outlined,
                    value: settings.showPhoto,
                    onChanged: (val) async {
                      await widget.storage.updateDisplaySettings(settings.copyWith(showPhoto: val));
                      setSheetState(() {});
                      setState(() {});
                    },
                  ),
                  _buildDisplayToggleTile(
                    title: 'Serial Number (Sl No)',
                    subtitle: 'Show sequential registration token (e.g. SL NO. #01)',
                    icon: Icons.format_list_numbered_rounded,
                    value: settings.showSlNo,
                    onChanged: (val) async {
                      await widget.storage.updateDisplaySettings(settings.copyWith(showSlNo: val));
                      setSheetState(() {});
                      setState(() {});
                    },
                  ),
                  _buildDisplayToggleTile(
                    title: 'Player Name',
                    subtitle: 'Show official player name',
                    icon: Icons.person_outline_rounded,
                    value: settings.showName,
                    onChanged: (val) async {
                      await widget.storage.updateDisplaySettings(settings.copyWith(showName: val));
                      setSheetState(() {});
                      setState(() {});
                    },
                  ),
                  _buildDisplayToggleTile(
                    title: 'Playing Role / Category',
                    subtitle: 'Show role (Batter, Bowler, Allrounder, WK)',
                    icon: Icons.sports_cricket_outlined,
                    value: settings.showCategory,
                    onChanged: (val) async {
                      await widget.storage.updateDisplaySettings(settings.copyWith(showCategory: val));
                      setSheetState(() {});
                      setState(() {});
                    },
                  ),
                  _buildDisplayToggleTile(
                    title: 'Hometown / Place',
                    subtitle: 'Show hometown, city, or district location',
                    icon: Icons.location_on_outlined,
                    value: settings.showPlace,
                    onChanged: (val) async {
                      await widget.storage.updateDisplaySettings(settings.copyWith(showPlace: val));
                      setSheetState(() {});
                      setState(() {});
                    },
                  ),
                  _buildDisplayToggleTile(
                    title: 'Jersey / Kit Number',
                    subtitle: 'Show kit/shirt number badge',
                    icon: Icons.numbers_rounded,
                    value: settings.showJerseyNumber,
                    onChanged: (val) async {
                      await widget.storage.updateDisplaySettings(settings.copyWith(showJerseyNumber: val));
                      setSheetState(() {});
                      setState(() {});
                    },
                  ),
                  _buildDisplayToggleTile(
                    title: 'Club / Team',
                    subtitle: 'Show current club or academy affiliation',
                    icon: Icons.shield_outlined,
                    value: settings.showClub,
                    onChanged: (val) async {
                      await widget.storage.updateDisplaySettings(settings.copyWith(showClub: val));
                      setSheetState(() {});
                      setState(() {});
                    },
                  ),
                  _buildDisplayToggleTile(
                    title: 'Jersey Size',
                    subtitle: 'Show shirt kit size (S, M, L, XL, etc.)',
                    icon: Icons.checkroom_outlined,
                    value: settings.showJerseySize,
                    onChanged: (val) async {
                      await widget.storage.updateDisplaySettings(settings.copyWith(showJerseySize: val));
                      setSheetState(() {});
                      setState(() {});
                    },
                  ),
                  _buildDisplayToggleTile(
                    title: 'Phone Number',
                    subtitle: 'Show contact phone number on screen',
                    icon: Icons.phone_outlined,
                    value: settings.showPhoneNumber,
                    onChanged: (val) async {
                      await widget.storage.updateDisplaySettings(settings.copyWith(showPhoneNumber: val));
                      setSheetState(() {});
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F5A38),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Save & Done', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDisplayToggleTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: value ? const Color(0xFF0F5A38).withValues(alpha: 0.05) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: value ? const Color(0xFF0F5A38).withValues(alpha: 0.3) : Colors.grey.shade300),
      ),
      child: Material(
        color: Colors.transparent,
        child: SwitchListTile(
          dense: true,
          value: value,
          activeThumbColor: const Color(0xFF0F5A38),
          activeTrackColor: const Color(0xFF0F5A38).withValues(alpha: 0.5),
          secondary: Icon(icon, color: value ? const Color(0xFF0F5A38) : Colors.grey.shade500),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: value ? Colors.black87 : Colors.grey.shade600, fontSize: 14)),
          subtitle: Text(subtitle, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          onChanged: onChanged,
        ),
      ),
    );
  }

  // --- REMAINING PLAYERS LIST ---
  void _showRemainingPlayersSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final pool = _getActivePool();
        return Container(
          height: MediaQuery.of(context).size.height * 0.88,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 14),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Available Pool (${pool.length} Players)',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Players ready to be spun on the wheel',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1),

              Expanded(
                child: pool.isEmpty
                    ? const Center(child: Text('No remaining players in this pool.'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: pool.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final p = pool[index];
                          final slNo = widget.storage.getPlayerSlNo(p);

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              children: [
                                _buildPortrait(p, size: 48),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '#${slNo.toString().padLeft(2, '0')} • ${p.category.label}',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF0F5A38)),
                                      ),
                                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                      Text('${p.place} • Kit #${p.jerseyNumber}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                    ],
                                  ),
                                ),
                                if (!widget.isSpectator)
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFFD700),
                                      foregroundColor: Colors.black,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () {
                                      Navigator.of(context).pop();
                                      _onPlayerSelectedManually(p);
                                    },
                                    child: const Text('Pick', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                  )
                                else
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF0F5A38),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () {
                                      Navigator.of(context).pop();
                                      _showFullScreenPlayerProfile(p);
                                    },
                                    child: const Text('Profile', style: TextStyle(fontSize: 12)),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- TOTAL POOL SHEET ---
  void _showTotalPoolSheet() {
    _showRemainingPlayersSheet();
  }

  // --- CUSTOM WHEEL & POOL SETTINGS MODAL ---
  void _showWheelSettingsSheet() {
    if (widget.isSpectator) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSettingsState) {
          final allPlaces = widget.storage.players
              .map((p) => p.place.trim())
              .where((pl) => pl.isNotEmpty)
              .toSet()
              .toList()..sort();

          return Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.tune_rounded, color: Color(0xFF0F5A38), size: 24),
                          SizedBox(width: 8),
                          Text('Wheel & Pool Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(ctx).pop()),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 16),

                  // 1. Spinning Time Slider & Presets
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Spinning Time / Duration:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFD700),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${_spinDurationSeconds.toStringAsFixed(1)}s',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Slider(
                    value: _spinDurationSeconds,
                    min: 2.0,
                    max: 10.0,
                    divisions: 16,
                    label: '${_spinDurationSeconds.toStringAsFixed(1)}s',
                    activeColor: const Color(0xFF0F5A38),
                    onChanged: (val) {
                      setState(() => _spinDurationSeconds = val);
                      setSettingsState(() {});
                    },
                  ),
                  Row(
                    children: [
                      _buildPresetDurationButton('2.5s', Icons.bolt_rounded, 2.5, setSettingsState),
                      const SizedBox(width: 6),
                      _buildPresetDurationButton('4.8s', Icons.timer_outlined, 4.8, setSettingsState),
                      const SizedBox(width: 6),
                      _buildPresetDurationButton('7.5s', Icons.movie_outlined, 7.5, setSettingsState),
                      const SizedBox(width: 6),
                      _buildPresetDurationButton('10s', Icons.hourglass_bottom_rounded, 10.0, setSettingsState),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 2. Wheel Slice Display Format
                  const Text('Wheel Slice Text Format:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: WheelLabelStyle.values.map((style) {
                      final isSelected = _wheelLabelStyle == style;
                      return ChoiceChip(
                        label: Text('${style.label} (${style.example})'),
                        selected: isSelected,
                        selectedColor: const Color(0xFFFFD700),
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.black : Colors.black87,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          fontSize: 12,
                        ),
                        onSelected: (_) {
                          setState(() => _wheelLabelStyle = style);
                          setSettingsState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // 3. Place / District Pool Filter
                  const Text('Filter Pool by Place / District:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: _filterPlace,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.location_on_outlined, color: Color(0xFF0F5A38)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All Places / All Kerala')),
                      ...allPlaces.map((pl) => DropdownMenuItem(value: pl, child: Text(pl))),
                    ],
                    onChanged: (val) {
                      setState(() => _filterPlace = val);
                      setSettingsState(() {});
                    },
                  ),
                  const SizedBox(height: 24),

                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F5A38),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Apply Wheel & Pool Settings', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPresetDurationButton(String label, IconData icon, double seconds, StateSetter setSettingsState) {
    final isSelected = (_spinDurationSeconds - seconds).abs() < 0.1;
    return Expanded(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          backgroundColor: isSelected ? const Color(0xFF0F5A38) : Colors.transparent,
          foregroundColor: isSelected ? Colors.white : Colors.black87,
          side: BorderSide(color: isSelected ? const Color(0xFF0F5A38) : Colors.grey.shade400),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () {
          setState(() => _spinDurationSeconds = seconds);
          setSettingsState(() {});
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: isSelected ? Colors.white : const Color(0xFF0F5A38)),
            const SizedBox(width: 3),
            Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildPurseMiniCell(String label, String value, {bool isHighlight = false}) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: isHighlight ? const Color(0xFF0F5A38).withValues(alpha: 0.08) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: isHighlight ? const Color(0xFF0F5A38).withValues(alpha: 0.3) : Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isHighlight ? const Color(0xFF0F5A38) : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  // --- TEAMS & SQUADS BOTTOM SHEET ---
  void _showTeamsDashboardSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final teams = widget.storage.teams;
          final unsoldPlayers = widget.storage.getUnsoldPlayers();

          return Container(
            height: MediaQuery.of(context).size.height * 0.88,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.isSpectator ? 'Team Purses & Squad Statistics' : 'Team Purses & Squad Roster',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            widget.isSpectator ? 'Live Budgets, Balances, Max Bids & Squad Details' : 'Budgets, Max Bid & Team Management',
                            style: const TextStyle(color: Colors.grey, fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!widget.isSpectator) ...[
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F5A38),
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('Add Team'),
                            onPressed: () => TeamManagementDialog.show(context, widget.storage),
                          ),
                          const SizedBox(width: 8),
                        ],
                        IconButton(
                          icon: const Icon(Icons.share_outlined, color: Color(0xFF0F5A38)),
                          tooltip: 'Share Summary for WhatsApp',
                          onPressed: () => _copyAuctionResultsToClipboard(),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    children: [
                      const SizedBox(height: 12),
                      ...teams.map((team) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: ExpansionTile(
                            leading: _buildTeamThumb(team.logoBase64, size: 38),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(team.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                ),
                                if (!widget.isSpectator) ...[
                                  // Edit Team Button
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.blue),
                                    tooltip: 'Edit Team & Logo',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => TeamManagementDialog.show(context, widget.storage, initialEditTeam: team),
                                  ),
                                  // Delete Team Button
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                    tooltip: 'Delete Team',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _confirmDeleteTeam(team),
                                  ),
                                ],
                              ],
                            ),
                            subtitle: Text(
                              'Balance: ₹${team.balance.toInt()} • Max Bid: ₹${team.maxBidAllowed.toInt()} • Slots: ${team.slotsRemaining}/${team.requiredPlayers}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            children: [
                              // Team Stats Table
                              Container(
                                margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.grey.shade200),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                                  children: [
                                    _buildTeamStat('Total Purse', '₹${team.totalPurse.toInt()}'),
                                    _buildTeamStat('Spent', '₹${team.totalSpent.toInt()}'),
                                    _buildTeamStat('Balance', '₹${team.balance.toInt()}', isGreen: true),
                                    _buildTeamStat('Max Bid', '₹${team.maxBidAllowed.toInt()}', isGold: true),
                                  ],
                                ),
                              ),
                              // Bought players list
                              if (team.boughtPlayers.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: Text('No players drafted yet for this team.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                                )
                              else
                                ...team.boughtPlayers.map((bp) {
                                  return ListTile(
                                    dense: true,
                                    leading: Text(bp.player.category.icon, style: const TextStyle(fontSize: 22)),
                                    title: Text(bp.player.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('${bp.player.category.label} • #${bp.player.jerseyNumber} • ${bp.player.place}'),
                                    trailing: Text(
                                      '₹${bp.bidAmount.toInt()}',
                                      style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF0F5A38), fontSize: 14),
                                    ),
                                  );
                                }),
                            ],
                          ),
                        ),
                      );
                      }),

                      const SizedBox(height: 16),

                      // Unsold Players Section
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'UNSOLD PLAYERS (${unsoldPlayers.length})',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.deepOrange),
                          ),
                          if (unsoldPlayers.isNotEmpty && !widget.isSpectator)
                            TextButton(
                              onPressed: () {
                                widget.storage.reEnterAllUnsoldToPool();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('All unsold players returned to the wheel pool!')),
                                );
                              },
                              child: const Text('Re-enter all to Pool'),
                            ),
                        ],
                      ),
                      if (unsoldPlayers.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('No unsold players at the moment.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                        )
                      else
                        ...unsoldPlayers.map((p) {
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.block, color: Colors.deepOrange, size: 18),
                            title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text('${p.category.label} • ${p.place}'),
                            trailing: !widget.isSpectator
                                ? TextButton(
                                    onPressed: () {
                                      widget.storage.reEnterPlayerToPool(p.id);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('${p.name} returned to the pool!')),
                                      );
                                    },
                                    child: const Text('Re-enter'),
                                  )
                                : null,
                          );
                        }),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- ADD OR EDIT TEAM DIALOG (WITH TEAM LOGO UPLOAD!) ---
  void _showAddOrEditTeamDialog({AuctionTeam? team}) {
    if (widget.isSpectator) return;
    final isEditing = team != null;
    final nameController = TextEditingController(text: team?.name ?? '');
    final purseController = TextEditingController(text: team?.totalPurse.toInt().toString() ?? '100000');
    final slotsController = TextEditingController(text: team?.requiredPlayers.toString() ?? '11');
    final basePriceController = TextEditingController(text: team?.minBasePrice.toInt().toString() ?? '1000');
    String? logoBase64 = team?.logoBase64;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(isEditing ? Icons.edit : Icons.add_moderator_rounded, color: const Color(0xFF0F5A38)),
                const SizedBox(width: 8),
                Text(isEditing ? 'Edit Team & Logo' : 'Add New Team', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Team Image Upload Area
                  Center(
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        _buildTeamThumb(logoBase64, size: 74),
                        PopupMenuButton<ImageSource>(
                          icon: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(color: Color(0xFFFFD700), shape: BoxShape.circle),
                            child: const Icon(Icons.camera_alt, size: 14, color: Colors.black),
                          ),
                          onSelected: (source) async {
                            try {
                              final XFile? image = await _picker.pickImage(
                                source: source,
                                maxWidth: 600,
                                maxHeight: 600,
                                imageQuality: 85,
                              );
                              if (image != null) {
                                final bytes = await image.readAsBytes();
                                setDialogState(() {
                                  logoBase64 = base64Encode(bytes);
                                });
                              }
                            } catch (e) {
                              debugPrint('Error picking team logo: $e');
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: ImageSource.gallery,
                              child: Row(children: [Icon(Icons.photo_library), SizedBox(width: 8), Text('Gallery')]),
                            ),
                            const PopupMenuItem(
                              value: ImageSource.camera,
                              child: Row(children: [Icon(Icons.camera_alt), SizedBox(width: 8), Text('Camera')]),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      icon: const Icon(Icons.image_outlined, size: 14),
                      label: Text(logoBase64 != null ? 'Change Logo' : 'Upload Team Logo'),
                      onPressed: () async {
                        try {
                          final XFile? image = await _picker.pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 600,
                            maxHeight: 600,
                            imageQuality: 85,
                          );
                          if (image != null) {
                            final bytes = await image.readAsBytes();
                            setDialogState(() {
                              logoBase64 = base64Encode(bytes);
                            });
                          }
                        } catch (e) {
                          debugPrint('Error picking logo: $e');
                        }
                      },
                    ),
                  ),
                  if (logoBase64 != null)
                    Center(
                      child: TextButton(
                        style: TextButton.styleFrom(foregroundColor: Colors.red, visualDensity: VisualDensity.compact),
                        onPressed: () => setDialogState(() => logoBase64 = null),
                        child: const Text('Remove Logo', style: TextStyle(fontSize: 11)),
                      ),
                    ),
                  const SizedBox(height: 10),

                  // Team Name
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Team Name *',
                      prefixIcon: const Icon(Icons.shield_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Total Purse
                  TextField(
                    controller: purseController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Total Purse Budget (₹) *',
                      prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Required Squad Slots
                  TextField(
                    controller: slotsController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Required Squad Players *',
                      prefixIcon: const Icon(Icons.group_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Minimum Base Price
                  TextField(
                    controller: basePriceController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Minimum Player Base Price (₹) *',
                      prefixIcon: const Icon(Icons.currency_rupee),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F5A38),
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  final name = nameController.text.trim();
                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter team name!')));
                    return;
                  }

                  final purse = double.tryParse(purseController.text.trim()) ?? 100000.0;
                  final slots = int.tryParse(slotsController.text.trim()) ?? 11;
                  final basePrice = double.tryParse(basePriceController.text.trim()) ?? 1000.0;

                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.of(ctx).pop();

                  if (isEditing) {
                    await widget.storage.updateAuctionTeam(
                      team.copyWith(
                        name: name,
                        logoBase64: logoBase64,
                        totalPurse: purse,
                        requiredPlayers: slots,
                        minBasePrice: basePrice,
                      ),
                    );
                    messenger.showSnackBar(SnackBar(content: Text('$name updated successfully!')));
                  } else {
                    await widget.storage.addAuctionTeam(
                      name: name,
                      logoBase64: logoBase64,
                      totalPurse: purse,
                      requiredPlayers: slots,
                      minBasePrice: basePrice,
                    );
                    messenger.showSnackBar(SnackBar(content: Text('$name added successfully!')));
                  }
                },
                child: Text(isEditing ? 'Save Changes' : 'Add Team'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteTeam(AuctionTeam team) {
    if (widget.isSpectator) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red),
            const SizedBox(width: 8),
            Text('Delete ${team.name}?'),
          ],
        ),
        content: Text(
          'Are you sure you want to delete ${team.name}? Any ${team.boughtPlayers.length} players drafted by this team will be returned to the auction pool.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.storage.deleteAuctionTeam(team.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${team.name} deleted and squad released to pool!')),
              );
            },
            child: const Text('Delete Team'),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamThumb(String? base64String, {double size = 30}) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(base64String);
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
            image: DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
          ),
        );
      } catch (e) {
        debugPrint('Team thumb error: $e');
      }
    }

    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: Color(0xFFFFD700),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Icon(Icons.shield_rounded, color: Colors.black, size: size * 0.6),
      ),
    );
  }

  Widget _buildTeamStat(String label, String value, {bool isGreen = false, bool isGold = false}) {
    Color color = Colors.black87;
    if (isGreen) color = const Color(0xFF0F5A38);
    if (isGold) color = const Color(0xFFD48B00);

    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: color)),
      ],
    );
  }

  void _copyAuctionResultsToClipboard() {
    final t = widget.storage.tournament;
    final teams = widget.storage.teams;
    final unsold = widget.storage.getUnsoldPlayers();

    final buffer = StringBuffer();
    buffer.writeln('*${t.name.toUpperCase()} - AUCTION REPORT*');
    buffer.writeln('*Venue:* ${t.venue}');
    buffer.writeln('');

    for (var team in teams) {
      buffer.writeln('[*${team.name.toUpperCase()}*]');
      buffer.writeln('  Total Purse: ₹${team.totalPurse.toInt()} | Spent: ₹${team.totalSpent.toInt()} | Balance: ₹${team.balance.toInt()}');
      buffer.writeln('  Max Bid Allowed: ₹${team.maxBidAllowed.toInt()} | Slots Remaining: ${team.slotsRemaining}/${team.requiredPlayers}');
      if (team.boughtPlayers.isNotEmpty) {
        buffer.writeln('  Squad:');
        for (var bp in team.boughtPlayers) {
          buffer.writeln('    • ${bp.player.name} (${bp.player.category.label}) - ₹${bp.bidAmount.toInt()} [J#${bp.player.jerseyNumber}]');
        }
      }
      buffer.writeln('');
    }

    if (unsold.isNotEmpty) {
      buffer.writeln('*UNSOLD PLAYERS (${unsold.length}):*');
      for (var u in unsold) {
        buffer.writeln('  • ${u.name} (${u.category.label})');
      }
    }

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Auction summary with purse & max bid details copied for WhatsApp!'),
        backgroundColor: Colors.teal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildPortrait(Player player, {double size = 60, double borderWidth = 2}) {
    if (player.photoBase64 != null && player.photoBase64!.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(player.photoBase64!);
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: borderWidth),
            image: DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
          ),
        );
      } catch (e) {
        debugPrint('Portrait error: $e');
      }
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: player.category.color.shade700,
        border: Border.all(color: const Color(0xFFFFD700), width: borderWidth),
      ),
      child: Center(
        child: Text(
          player.name.isNotEmpty ? player.name[0].toUpperCase() : 'C',
          style: TextStyle(color: Colors.white, fontSize: size * 0.4, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.storage,
      builder: (context, _) {
        if (!widget.storage.isAdminLoggedIn && !widget.isSpectator) {
          return Scaffold(
            backgroundColor: const Color(0xFF072417),
            appBar: AppBar(
              backgroundColor: const Color(0xFF0F5A38),
              title: const Text('Auction Wheel (Admin Access Required)'),
            ),
            body: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 440),
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F5A38).withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.admin_panel_settings_rounded,
                        size: 48,
                        color: Color(0xFF0F5A38),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Admin Control Required',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F5A38),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'The Player Auction Wheel and bidding controls are restricted to tournament administrators.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.grey.shade700, height: 1.4),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F5A38),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.lock_open_rounded),
                      label: const Text('Enter Admin PIN to Unlock', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      onPressed: () => AdminLoginDialog.show(context, widget.storage),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final pool = _getActivePool();
        final totalPlayers = widget.storage.players.length;
        final soldCount = widget.storage.teams.fold<int>(0, (sum, t) => sum + t.boughtPlayers.length);
        final unsoldCount = widget.storage.unsoldPlayerIds.length;

        return Scaffold(
          backgroundColor: const Color(0xFF072417), // Deep Stadium Green
          appBar: AppBar(
            backgroundColor: const Color(0xFF0F5A38),
            title: Row(
              children: [
                _buildTournamentLogoAvatar(widget.storage.tournament.logoBase64, size: 28),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Cricket Auction Spinning Wheel',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.groups_rounded, color: Color(0xFFFFD700)),
                tooltip: 'Team Squads & Banners',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (ctx) => TeamSquadsScreen(storage: widget.storage, isSpectator: widget.isSpectator),
                    ),
                  );
                },
              ),
              if (widget.isSpectator)
                IconButton(
                  icon: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFFFD700)),
                  tooltip: 'Team Purses & Stats',
                  onPressed: _showTeamsDashboardSheet,
                ),
              if (!widget.isSpectator) ...[
                IconButton(
                  icon: const Icon(Icons.cloud_sync_rounded),
                  tooltip: 'Google Database Cloud Sync',
                  onPressed: () => CloudSyncDialog.show(context, widget.storage),
                ),
                IconButton(
                  icon: const Icon(Icons.tune_rounded),
                  tooltip: 'Spinning Time & Pool Customization',
                  onPressed: _showWheelSettingsSheet,
                ),
                IconButton(
                  icon: const Icon(Icons.visibility_outlined),
                  tooltip: 'Post-Spin Display Settings',
                  onPressed: _showDisplaySettingsSheet,
                ),
                IconButton(
                  icon: const Icon(Icons.person_search_rounded),
                  tooltip: 'Select Player Manually',
                  onPressed: _showManualPlayerSelectionSheet,
                ),
                IconButton(
                  icon: const Icon(Icons.shield_outlined),
                  tooltip: 'Teams, Logos & Purses',
                  onPressed: _showTeamsDashboardSheet,
                ),
                IconButton(
                  icon: const Icon(Icons.restart_alt_rounded),
                  tooltip: 'Reset Auction Bidding',
                  onPressed: () {
                    widget.storage.resetAuctionState();
                    setState(() => _lastSelectedPlayer = null);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Auction reset! All players returned to the wheel pool.')),
                    );
                  },
                ),
              ],
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (widget.isSpectator)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2C3E50), Color(0xFF1A252F)],
                      ),
                      border: Border(bottom: BorderSide(color: Colors.amber.shade400, width: 1.5)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.visibility_rounded, size: 16, color: Colors.amber),
                        SizedBox(width: 8),
                        Text(
                          'LIVE SPECTATOR VIEW • NON-EDITABLE AUCTION STREAM',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                // Tournament Branding Header in Auction Table (Name & Logo)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F5A38),
                    border: Border(
                      bottom: BorderSide(
                        color: const Color(0xFFFFD700).withValues(alpha: 0.5),
                        width: 1.5,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      _buildTournamentLogoAvatar(widget.storage.tournament.logoBase64, size: 38),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.storage.tournament.name.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFFFD700),
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              '${widget.storage.tournament.venue} • Official Live Auction Table',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.4)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.sensors_rounded, color: Colors.greenAccent, size: 14),
                            SizedBox(width: 5),
                            Text(
                              'AUCTION LIVE',
                              style: TextStyle(
                                color: Colors.greenAccent,
                                fontWeight: FontWeight.w900,
                                fontSize: 10,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Top Live Stats Bar (ALL ARE CLICKABLE TO VIEW LISTS!)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  color: Colors.black.withValues(alpha: 0.35),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatPill('TOTAL POOL', '$totalPlayers', Colors.white70, onTap: _showTotalPoolSheet),
                      _buildStatPill('REMAINING', '${pool.length}', const Color(0xFFFFD700), onTap: _showRemainingPlayersSheet),
                      _buildStatPill('SOLD', '$soldCount', Colors.greenAccent, onTap: _showSoldPlayersSheet),
                      _buildStatPill('UNSOLD', '$unsoldCount', Colors.orangeAccent, onTap: _showUnsoldPlayersSheet),
                      if (widget.storage.excludedPlayerIds.isNotEmpty)
                        _buildStatPill('EXCLUDED', '${widget.storage.excludedPlayerIds.length}', Colors.amber, onTap: _showExcludedPlayersSheet),
                    ],
                  ),
                ),

                // Settings Bar & Category Filter Bar
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      // Quick Settings Chip (Hidden from Spectators)
                      if (!widget.isSpectator)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: const Icon(Icons.tune_rounded, size: 14, color: Colors.black),
                            backgroundColor: const Color(0xFFFFD700),
                            label: Text(
                              '${_spinDurationSeconds.toStringAsFixed(1)}s Spin • ${_wheelLabelStyle.label}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Colors.black),
                            ),
                            onPressed: _showWheelSettingsSheet,
                          ),
                        ),
                      _buildFilterTab('All Roles (${widget.storage.getAvailableAuctionPlayers().length})', null),
                      ...PlayingCategory.values.map(
                        (cat) {
                          final count = widget.storage.getAvailableAuctionPlayers(category: cat).length;
                          return _buildFilterTab('${cat.label} ($count)', cat);
                        },
                      ),
                    ],
                  ),
                ),

                // Main Wheel Area
                Expanded(
                  child: Center(
                    child: pool.isEmpty
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.emoji_events, size: 72, color: Color(0xFFFFD700)),
                              const SizedBox(height: 16),
                              const Text(
                                'No Remaining Players in this Pool!',
                                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '$soldCount Players Sold • $unsoldCount Players Unsold',
                                style: const TextStyle(color: Colors.white70),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (!widget.isSpectator) ...[
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFFFFD700),
                                        foregroundColor: Colors.black,
                                      ),
                                      icon: const Icon(Icons.tune_rounded),
                                      label: const Text('Change Filters'),
                                      onPressed: _showWheelSettingsSheet,
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0F5A38),
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: const Icon(Icons.check_circle_outline),
                                    label: const Text('View Sold Players'),
                                    onPressed: _showSoldPlayersSheet,
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Stack(
                            alignment: Alignment.center,
                            children: [
                              // Outer Ring Shadow
                              Container(
                                width: 320,
                                height: 320,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.5),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                              ),

                              // Spinning Animated Wheel (WITH CUSTOM LABEL FORMAT & SL NO.)
                              AnimatedBuilder(
                                animation: _spinController,
                                builder: (context, child) {
                                  final angle = _isSpinning ? _spinAnimation.value : _currentAngle;
                                  return Transform.rotate(
                                    angle: angle,
                                    child: CustomPaint(
                                      size: const Size(300, 300),
                                      painter: AuctionWheelPainter(
                                        players: pool,
                                        storage: widget.storage,
                                        labelStyle: _wheelLabelStyle,
                                      ),
                                    ),
                                  );
                                },
                              ),

                              // Center Wheel Button (Disabled in Spectator Mode)
                              GestureDetector(
                                onTap: widget.isSpectator ? null : (_isSpinning ? null : _spinTheWheel),
                                child: Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: widget.isSpectator
                                        ? LinearGradient(
                                            colors: [Colors.grey.shade800, Colors.grey.shade900],
                                          )
                                        : const LinearGradient(
                                            colors: [Color(0xFFFFD700), Color(0xFFD48B00)],
                                          ),
                                    border: Border.all(
                                      color: widget.isSpectator ? const Color(0xFFFFD700) : Colors.white,
                                      width: 3,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.35),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        if (widget.isSpectator) ...[
                                          const Icon(Icons.visibility_rounded, color: Color(0xFFFFD700), size: 16),
                                          const SizedBox(height: 2),
                                          const Text(
                                            'LIVE',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 12,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                        ] else ...[
                                          Text(
                                            _isSpinning ? 'SPINNING' : 'SPIN!',
                                            style: const TextStyle(
                                              color: Colors.black,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 13,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              // Top Pointer (12 o'clock)
                              Positioned(
                                top: 14,
                                child: Container(
                                  width: 24,
                                  height: 32,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: const BoxDecoration(
                                    color: Colors.transparent,
                                  ),
                                  child: CustomPaint(painter: TrianglePointerPainter()),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                // Bottom CTA Buttons & Recent Selected Player with Sl No.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_lastSelectedPlayer != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            children: [
                              _buildPortrait(_lastSelectedPlayer!, size: 40),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'SL NO. #${widget.storage.getPlayerSlNo(_lastSelectedPlayer!).toString().padLeft(2, '0')}',
                                      style: const TextStyle(
                                        color: Color(0xFFFFD700),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      _lastSelectedPlayer!.name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFFFD700),
                                  side: const BorderSide(color: Color(0xFFFFD700)),
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                ),
                                icon: const Icon(Icons.fullscreen, size: 15),
                                label: const Text('Full View', style: TextStyle(fontSize: 11.5)),
                                onPressed: () => _showFullScreenPlayerProfile(_lastSelectedPlayer!),
                              ),
                              if (!widget.isSpectator) ...[
                                const SizedBox(width: 6),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFD700),
                                    foregroundColor: Colors.black,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                  ),
                                  icon: const Icon(Icons.gavel_rounded, size: 15),
                                  label: const Text('Bid', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5)),
                                  onPressed: () => _showAuctionBiddingDialog(_lastSelectedPlayer!),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (widget.isSpectator)
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0F5A38),
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(50),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  elevation: 3,
                                ),
                                icon: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFFFD700), size: 20),
                                label: const Text(
                                  'TEAM PURSES & STATS',
                                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5, letterSpacing: 0.5),
                                ),
                                onPressed: _showTeamsDashboardSheet,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(50),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                                  ),
                                ),
                                icon: const Icon(Icons.groups_rounded, color: Color(0xFFFFD700), size: 20),
                                label: const Text(
                                  'SQUAD LISTS',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, letterSpacing: 0.5),
                                ),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (ctx) => TeamSquadsScreen(storage: widget.storage, isSpectator: true),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFFD700),
                                  foregroundColor: Colors.black,
                                  minimumSize: const Size.fromHeight(50),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  elevation: 4,
                                ),
                                icon: const Icon(Icons.sync_rounded, size: 22),
                                label: Text(
                                  _isSpinning ? 'SPINNING...' : 'SPIN WHEEL (${pool.length})',
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5, letterSpacing: 0.5),
                                ),
                                onPressed: _isSpinning || pool.isEmpty ? null : _spinTheWheel,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(50),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                                  ),
                                ),
                                icon: const Icon(Icons.person_search_rounded, size: 20, color: Color(0xFFFFD700)),
                                label: const Text(
                                  'MANUAL',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, letterSpacing: 0.5),
                                ),
                                onPressed: _showManualPlayerSelectionSheet,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatPill(String label, String value, Color color, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(width: 3),
                Icon(Icons.chevron_right, size: 14, color: color.withValues(alpha: 0.7)),
              ],
            ),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterTab(String label, PlayingCategory? category) {
    final isSelected = _filterCategory == category;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        avatar: Icon(
          category != null ? category.materialIcon : Icons.sports_cricket_rounded,
          size: 15,
          color: isSelected ? Colors.black : Colors.white70,
        ),
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => setState(() => _filterCategory = category),
        selectedColor: const Color(0xFFFFD700),
        backgroundColor: Colors.white.withValues(alpha: 0.1),
        labelStyle: TextStyle(
          color: isSelected ? Colors.black : Colors.white,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 12,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

class AuctionWheelPainter extends CustomPainter {
  final List<Player> players;
  final PlayerStorageService storage;
  final WheelLabelStyle labelStyle;

  AuctionWheelPainter({
    required this.players,
    required this.storage,
    this.labelStyle = WheelLabelStyle.slNoAndName,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    if (players.isEmpty) return;

    final sectorAngle = (2 * math.pi) / players.length;

    final List<Color> palette = [
      const Color(0xFF0F5A38), // Green
      const Color(0xFF1565C0), // Blue
      const Color(0xFFD84315), // Deep Orange
      const Color(0xFF6A1B9A), // Purple
      const Color(0xFF00838F), // Cyan
      const Color(0xFFC2185B), // Pink
      const Color(0xFF2E7D32), // Forest Green
      const Color(0xFFE65100), // Amber-Orange
    ];

    for (int i = 0; i < players.length; i++) {
      final player = players[i];
      final startAngle = i * sectorAngle;

      final paint = Paint()
        ..color = palette[i % palette.length]
        ..style = PaintingStyle.fill;

      // Draw Sector Arc
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sectorAngle,
        true,
        paint,
      );

      // Draw Divider Line
      final linePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.4)
        ..strokeWidth = 1.5;
      final edgeX = center.dx + radius * math.cos(startAngle);
      final edgeY = center.dy + radius * math.sin(startAngle);
      canvas.drawLine(center, Offset(edgeX, edgeY), linePaint);

      // Draw Player Label along Sector Radius with Custom Style!
      final textAngle = startAngle + (sectorAngle / 2);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(textAngle);

      final slNo = storage.getPlayerSlNo(player);
      String labelText;
      switch (labelStyle) {
        case WheelLabelStyle.slNoAndName:
          labelText = '#${slNo.toString().padLeft(2, '0')} ${player.name.trim().split(' ').first}';
          break;
        case WheelLabelStyle.fullName:
          labelText = player.name.trim();
          break;
        case WheelLabelStyle.slNoAndJersey:
          labelText = '#${slNo.toString().padLeft(2, '0')} (#${player.jerseyNumber})';
          break;
        case WheelLabelStyle.roleAndName:
          labelText = '${player.category.icon} ${player.name.trim().split(' ').first}';
          break;
      }

      final textSpan = TextSpan(
        text: labelText,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.3,
        ),
      );

      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
        maxLines: 1,
      );
      textPainter.layout(maxWidth: radius * 0.65);

      textPainter.paint(canvas, Offset(radius * 0.30, -textPainter.height / 2));
      canvas.restore();
    }

    // Outer Rim Border
    final rimPaint = Paint()
      ..color = const Color(0xFFFFD700)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawCircle(center, radius, rimPaint);
  }

  @override
  bool shouldRepaint(covariant AuctionWheelPainter oldPainter) =>
      oldPainter.players != players ||
      oldPainter.storage != storage ||
      oldPainter.labelStyle != labelStyle;
}

class TrianglePointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.redAccent
      ..style = PaintingStyle.fill;

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();

    canvas.drawPath(path, shadowPaint);
    canvas.drawPath(path, paint);

    final whiteTrim = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(path, whiteTrim);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldPainter) => false;
}

class _ManualPlayerSelectionModal extends StatefulWidget {
  final PlayerStorageService storage;
  final ValueChanged<Player> onPlayerSelected;

  const _ManualPlayerSelectionModal({
    required this.storage,
    required this.onPlayerSelected,
  });

  @override
  State<_ManualPlayerSelectionModal> createState() => _ManualPlayerSelectionModalState();
}

class _ManualPlayerSelectionModalState extends State<_ManualPlayerSelectionModal> {
  final TextEditingController _searchController = TextEditingController();
  int _tabIndex = 0; // 0: Available Pool, 1: Unsold, 2: All Registered
  PlayingCategory? _filterCategory;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();

    // Source list based on tab
    List<Player> sourceList;
    if (_tabIndex == 0) {
      sourceList = widget.storage.getAvailableAuctionPlayers(category: _filterCategory);
    } else if (_tabIndex == 1) {
      sourceList = widget.storage.getUnsoldPlayers();
      if (_filterCategory != null) {
        sourceList = sourceList.where((p) => p.category == _filterCategory).toList();
      }
    } else if (_tabIndex == 2) {
      sourceList = widget.storage.getExcludedAuctionPlayers();
      if (_filterCategory != null) {
        sourceList = sourceList.where((p) => p.category == _filterCategory).toList();
      }
    } else {
      sourceList = widget.storage.players;
      if (_filterCategory != null) {
        sourceList = sourceList.where((p) => p.category == _filterCategory).toList();
      }
    }

    // Filter by query
    final filteredPlayers = sourceList.where((p) {
      if (query.isEmpty) return true;
      final slNo = widget.storage.getPlayerSlNo(p);
      final slNoStr = slNo.toString();
      final name = p.name.toLowerCase();
      final place = p.place.toLowerCase();
      final jersey = p.jerseyNumber.toLowerCase();
      final club = (p.club ?? '').toLowerCase();
      final cat = p.category.label.toLowerCase();

      return name.contains(query) ||
          place.contains(query) ||
          jersey.contains(query) ||
          club.contains(query) ||
          cat.contains(query) ||
          slNoStr.contains(query) ||
          query == '#$slNoStr';
    }).toList();

    final availableCount = widget.storage.getAvailableAuctionPlayers().length;
    final unsoldCount = widget.storage.getUnsoldPlayers().length;
    final excludedCount = widget.storage.excludedPlayerIds.length;
    final totalCount = widget.storage.players.length;

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 14),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                const Icon(Icons.person_search_rounded, color: Color(0xFF0F5A38), size: 26),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select Player Manually',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Pick any registered or unsold player for the auction block',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search by Sl No, name, place, jersey, role...',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF0F5A38)),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.grey.shade100,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFF0F5A38), width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Pool Tabs (Available / Unsold / Excluded / All)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: _buildSegmentButton(0, 'In Pool ($availableCount)', Icons.check_circle_outline),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _buildSegmentButton(1, 'Unsold ($unsoldCount)', Icons.block),
                ),
                if (excludedCount > 0) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: _buildSegmentButton(2, 'Excluded ($excludedCount)', Icons.remove_circle_outline),
                  ),
                ],
                const SizedBox(width: 6),
                Expanded(
                  child: _buildSegmentButton(excludedCount > 0 ? 3 : 2, 'All ($totalCount)', Icons.groups_outlined),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Category Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _buildCategoryChip('All Roles', null),
                ...PlayingCategory.values.map(
                  (cat) => _buildCategoryChip(cat.label, cat),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),

          // Results List
          Expanded(
            child: filteredPlayers.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off_rounded, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text(
                          query.isNotEmpty ? 'No players matching "$query"' : 'No players in this pool.',
                          style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    itemCount: filteredPlayers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final p = filteredPlayers[index];
                      final slNo = widget.storage.getPlayerSlNo(p);
                      final isSold = widget.storage.isPlayerSold(p.id);
                      final isUnsold = widget.storage.isPlayerUnsold(p.id);
                            final isExcluded = widget.storage.isPlayerExcludedFromAuction(p.id);
                      final soldTeam = isSold ? widget.storage.getTeamForPlayer(p.id) : null;
                      final boughtInfo = isSold ? widget.storage.getBoughtInfoForPlayer(p.id) : null;

                      return Container(
                        decoration: BoxDecoration(
                          color: isSold ? Colors.grey.shade100 : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSold
                                ? Colors.grey.shade300
                                : (isUnsold ? Colors.orange.shade300 : const Color(0xFF0F5A38).withValues(alpha: 0.3)),
                            width: isSold ? 1 : 1.5,
                          ),
                          boxShadow: [
                            if (!isSold)
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                          ],
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          leading: Stack(
                            alignment: Alignment.topLeft,
                            children: [
                              _buildPlayerThumb(p),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFD700),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: Colors.black54, width: 0.5),
                                ),
                                child: Text(
                                  '#${slNo.toString().padLeft(2, '0')}',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  p.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: isSold ? Colors.grey.shade700 : Colors.black87,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: p.category.color.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(p.category.icon, style: const TextStyle(fontSize: 12)),
                                    const SizedBox(width: 4),
                                    Text(
                                      p.category.label,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: p.category.color.shade900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 3),
                              Text(
                                '${p.place} • Jersey #${p.jerseyNumber} (${p.jerseySize.label}) • ${(p.club != null && p.club!.isNotEmpty) ? p.club : 'Independent'}',
                                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                              ),
                              const SizedBox(height: 4),
                              if (isSold && soldTeam != null && boughtInfo != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.green.shade300),
                                  ),
                                  child: Text(
                                    'SOLD TO ${soldTeam.name.toUpperCase()} (₹${boughtInfo.bidAmount.toInt()})',
                                    style: TextStyle(
                                      color: Colors.green.shade800,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11,
                                    ),
                                  ),
                                )
                              else if (isUnsold)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.orange.shade300),
                                  ),
                                  child: const Text(
                                    'UNSOLD (Tap to Re-Enter Auction)',
                                    style: TextStyle(
                                      color: Colors.deepOrange,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                )
                              else if (isExcluded)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.amber.shade400),
                                  ),
                                  child: Text(
                                    'Excluded from Auction',
                                    style: TextStyle(
                                      color: Colors.amber.shade900,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          trailing: isSold
                              ? const Chip(
                                  label: Text('SOLD', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                                  visualDensity: VisualDensity.compact,
                                  backgroundColor: Colors.black12,
                                )
                              : ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isUnsold
                                        ? Colors.deepOrange
                                        : (isExcluded ? Colors.amber.shade700 : const Color(0xFFFFD700)),
                                    foregroundColor: (isUnsold || isExcluded) ? Colors.white : Colors.black,
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () => widget.onPlayerSelected(p),
                                  child: Text(
                                    isUnsold
                                        ? 'Re-Auction'
                                        : (isExcluded ? 'Include & Spin' : 'Select'),
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                                  ),
                                ),
                          onTap: isSold ? null : () => widget.onPlayerSelected(p),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentButton(int index, String label, IconData icon) {
    final isSelected = _tabIndex == index;
    return InkWell(
      onTap: () => setState(() => _tabIndex = index),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F5A38) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFF0F5A38) : Colors.grey.shade300,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: isSelected ? Colors.white : Colors.grey.shade700),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? Colors.white : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String label, PlayingCategory? category) {
    final isSelected = _filterCategory == category;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        avatar: Icon(
          category != null ? category.materialIcon : Icons.sports_cricket_rounded,
          size: 14,
          color: isSelected ? Colors.black : Colors.grey.shade700,
        ),
        label: Text(label),
        selected: isSelected,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => setState(() => _filterCategory = category),
        selectedColor: const Color(0xFFFFD700),
        backgroundColor: Colors.grey.shade100,
        labelStyle: TextStyle(
          color: isSelected ? Colors.black : Colors.black87,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 11,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildPlayerThumb(Player p) {
    if (p.photoBase64 != null && p.photoBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(p.photoBase64!);
        return CircleAvatar(
          radius: 24,
          backgroundImage: MemoryImage(bytes),
        );
      } catch (e) {
        debugPrint('Thumb error: $e');
      }
    }
    return CircleAvatar(
      radius: 24,
      backgroundColor: p.category.color.shade700,
      child: Text(
        p.name.isNotEmpty ? p.name[0].toUpperCase() : 'C',
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
      ),
    );
  }
}

// ============================================================================
// FULL SCREEN PLAYER PROFILE VIEW (ZOOMABLE WITH INTERACTIVE VIEWER & DISPLAY FILTER)
// ============================================================================

class _FullScreenPlayerProfileView extends StatefulWidget {
  final Player player;
  final PlayerStorageService storage;
  final VoidCallback onStartBidding;
  final void Function(String base64, String name) onShowPhoto;
  final bool isSpectator;

  const _FullScreenPlayerProfileView({
    required this.player,
    required this.storage,
    required this.onStartBidding,
    required this.onShowPhoto,
    this.isSpectator = false,
  });

  @override
  State<_FullScreenPlayerProfileView> createState() => _FullScreenPlayerProfileViewState();
}

class _FullScreenPlayerProfileViewState extends State<_FullScreenPlayerProfileView> {
  final TransformationController _transformController = TransformationController();
  double _currentScale = 1.0;

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _zoom(double factor) {
    final nextScale = (_currentScale * factor).clamp(0.5, 4.0);
    _transformController.value = Matrix4.diagonal3Values(nextScale, nextScale, 1.0);
    setState(() {
      _currentScale = nextScale;
    });
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
    setState(() {
      _currentScale = 1.0;
    });
  }

  Widget _buildTournamentLogoAvatar(String? base64String, {double size = 32}) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final bytes = base64Decode(base64String);
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
            image: DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
          ),
        );
      } catch (_) {}
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0F5A38),
        border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
      ),
      child: Icon(Icons.sports_cricket_rounded, size: size * 0.55, color: const Color(0xFFFFD700)),
    );
  }

  Widget _buildProfileRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFFFFD700)),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        const Spacer(),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final displaySettings = widget.storage.displaySettings;
    final tournament = widget.storage.tournament;
    final slNo = widget.storage.getPlayerSlNo(widget.player);
    final player = widget.player;

    final size = MediaQuery.of(context).size;
    final screenHeight = size.height;
    final screenWidth = size.width;
    // Profile image container occupies at least half of the screen height!
    final heroHeight = (screenHeight * 0.52).clamp(360.0, 720.0);
    final isWideScreen = screenWidth >= 900;

    Uint8List? photoBytes;
    if (displaySettings.showPhoto && player.photoBase64 != null && player.photoBase64!.isNotEmpty) {
      try {
        photoBytes = base64Decode(player.photoBase64!);
      } catch (e) {
        debugPrint('Error decoding photoBytes: $e');
      }
    }

    // HERO PROFILE IMAGE CARD (AT LEAST HALF OF SCREEN HEIGHT)
    final heroImageWidget = Container(
      width: double.infinity,
      height: heroHeight,
      decoration: BoxDecoration(
        color: const Color(0xFF03160C),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFD700), width: 3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Photo Background + Foreground
            if (photoBytes != null) ...[
              // Bokeh Blurred Background to fill the entire half screen
              Image.memory(
                photoBytes,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              ),
              BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  color: Colors.black.withValues(alpha: 0.45),
                ),
              ),
              // Sharp High-Res Foreground Image with tap-to-zoom
              GestureDetector(
                onTap: () => widget.onShowPhoto(player.photoBase64!, player.name),
                child: Center(
                  child: Image.memory(
                    photoBytes,
                    fit: BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              ),
            ] else ...[
              // If no photo was uploaded or photo is hidden, display large 3D Jersey and monogram
              Center(
                child: CricketJerseyWidget(
                  playerName: displaySettings.showName ? player.name : '',
                  jerseyNumber: displaySettings.showJerseyNumber ? player.jerseyNumber : '',
                  category: player.category,
                  width: 210,
                  height: 240,
                ),
              ),
            ],

            // Top-Left: Sl No. Badge (Strictly Respects displaySettings)
            if (displaySettings.showSlNo)
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD700),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Text(
                    'SL NO. #${slNo.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),

            // Top-Right: Zoom / Fullscreen Button
            if (photoBytes != null)
              Positioned(
                top: 16,
                right: 16,
                child: GestureDetector(
                  onTap: () => widget.onShowPhoto(player.photoBase64!, player.name),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.zoom_in, color: Color(0xFFFFD700), size: 18),
                        SizedBox(width: 6),
                        Text(
                          'Tap to Zoom',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Bottom Gradient Overlay with Player Name & Category (Strictly Respects displaySettings)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.95),
                      Colors.black.withValues(alpha: 0.6),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (displaySettings.showCategory)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: player.category.color.shade800,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(player.category.icon, style: const TextStyle(fontSize: 14)),
                                const SizedBox(width: 4),
                                Text(
                                  player.category.label.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (displaySettings.showPlace && player.place.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.location_on_outlined, size: 14, color: Colors.white),
                                const SizedBox(width: 4),
                                Text(
                                  player.place,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (displaySettings.showJerseyNumber && player.jerseyNumber.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD700).withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFFFD700), width: 1),
                            ),
                            child: Text(
                              'KIT #${player.jerseyNumber}',
                              style: const TextStyle(
                                color: Color(0xFFFFD700),
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (displaySettings.showName) ...[
                      const SizedBox(height: 8),
                      Text(
                        player.name.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    // DETAILS COLUMN (JERSEY PREVIEW, STATS TABLE, ACTIONS)
    final detailsWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 3D Jersey preview & Quick stats row
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
          ),
          child: Row(
            children: [
              CricketJerseyWidget(
                playerName: displaySettings.showName ? player.name : '',
                jerseyNumber: displaySettings.showJerseyNumber ? player.jerseyNumber : '',
                category: player.category,
                width: 100,
                height: 120,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'OFFICIAL SQUAD DOSSIER',
                      style: TextStyle(
                        color: Color(0xFFFFD700),
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                        letterSpacing: 0.8,
                      ),
                    ),
                    if (displaySettings.showName) ...[
                      const SizedBox(height: 4),
                      Text(
                        player.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (displaySettings.showCategory) 'Role: ${player.category.label}',
                        if (displaySettings.showJerseySize) 'Size: ${player.jerseySize.label}',
                      ].join(' • '),
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    if (displaySettings.showClub && player.club != null && player.club!.isNotEmpty)
                      Text(
                        'Club: ${player.club!}',
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Player Stats Grid (Strictly Respects displaySettings)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
          ),
          child: Column(
            children: [
              if (displaySettings.showPlace && player.place.isNotEmpty) ...[
                _buildProfileRow('Hometown / Place', player.place, Icons.location_on_outlined),
                const Divider(color: Colors.white24, height: 20),
              ],
              if (displaySettings.showClub && player.club != null && player.club!.isNotEmpty) ...[
                _buildProfileRow('Club / Team', player.club!, Icons.shield_outlined),
                const Divider(color: Colors.white24, height: 20),
              ],
              if (displaySettings.showJerseyNumber && player.jerseyNumber.isNotEmpty) ...[
                _buildProfileRow(
                  'Jersey Kit',
                  displaySettings.showJerseySize
                      ? '#${player.jerseyNumber} (Size: ${player.jerseySize.label})'
                      : '#${player.jerseyNumber}',
                  Icons.checkroom_outlined,
                ),
                const Divider(color: Colors.white24, height: 20),
              ] else if (displaySettings.showJerseySize) ...[
                _buildProfileRow('Jersey Size', player.jerseySize.label, Icons.checkroom_outlined),
                const Divider(color: Colors.white24, height: 20),
              ],
              if (player.battingStyle != null && player.battingStyle!.isNotEmpty) ...[
                _buildProfileRow('Batting Hand', player.battingStyle!, Icons.sports_cricket_outlined),
                const Divider(color: Colors.white24, height: 20),
              ],
              if (player.bowlingStyle != null && player.bowlingStyle!.isNotEmpty) ...[
                _buildProfileRow('Bowling Style', player.bowlingStyle!, Icons.sports_baseball_outlined),
                const Divider(color: Colors.white24, height: 20),
              ],
              if (displaySettings.showPhoneNumber && player.phoneNumber.isNotEmpty) ...[
                _buildProfileRow('Contact Phone', player.phoneNumber, Icons.phone_outlined),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Actions
        if (!widget.isSpectator) ...[
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFD700),
              foregroundColor: Colors.black,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 4,
            ),
            icon: const Icon(Icons.gavel_rounded),
            label: const Text(
              'Place Bid in Auction Console',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.5),
            ),
            onPressed: widget.onStartBidding,
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white38),
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Back to Wheel'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: const Color(0xFF062316),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F5A38),
        title: Row(
          children: [
            _buildTournamentLogoAvatar(tournament.logoBase64, size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tournament.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${displaySettings.showSlNo ? "SL NO. #${slNo.toString().padLeft(2, '0')} • " : ""}${displaySettings.showName ? player.name : "Player Profile"}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          // Zoom Out Button
          IconButton(
            icon: const Icon(Icons.zoom_out, color: Colors.white70),
            tooltip: 'Zoom Out',
            onPressed: () => _zoom(0.8),
          ),
          // Zoom Level Indicator Badge
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFD700), width: 1),
              ),
              child: Text(
                '${(_currentScale * 100).round()}%',
                style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold, fontSize: 11),
              ),
            ),
          ),
          // Zoom In Button
          IconButton(
            icon: const Icon(Icons.zoom_in, color: Color(0xFFFFD700)),
            tooltip: 'Zoom In Profile',
            onPressed: () => _zoom(1.25),
          ),
          // Reset Zoom Button
          IconButton(
            icon: const Icon(Icons.restart_alt_rounded),
            tooltip: 'Reset Zoom (100%)',
            onPressed: _resetZoom,
          ),
          if (photoBytes != null)
            IconButton(
              icon: const Icon(Icons.fullscreen_rounded),
              tooltip: 'View Photo Zoomable',
              onPressed: () => widget.onShowPhoto(player.photoBase64!, player.name),
            ),
          if (!widget.isSpectator)
            IconButton(
              icon: const Icon(Icons.gavel_rounded),
              tooltip: 'Start Bidding in Console',
              onPressed: widget.onStartBidding,
            ),
        ],
      ),
      body: Stack(
        children: [
          // Zoomable Interactive Viewer
          InteractiveViewer(
            transformationController: _transformController,
            panEnabled: true,
            scaleEnabled: true,
            minScale: 0.5,
            maxScale: 4.0,
            boundaryMargin: const EdgeInsets.all(120),
            onInteractionUpdate: (_) {
              setState(() {
                _currentScale = _transformController.value.getMaxScaleOnAxis();
              });
            },
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Container(
                  constraints: BoxConstraints(maxWidth: isWideScreen ? 1100 : 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Tournament Branding Banner (Name & Logo in Profile Screen)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          children: [
                            _buildTournamentLogoAvatar(tournament.logoBase64, size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    tournament.name.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFFFD700),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  Text(
                                    '${tournament.venue} • Official Player Profile & Dossier',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Profile layout (Wide vs Standard)
                      if (isWideScreen)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 5, child: heroImageWidget),
                            const SizedBox(width: 24),
                            Expanded(flex: 6, child: detailsWidget),
                          ],
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            heroImageWidget,
                            const SizedBox(height: 20),
                            detailsWidget,
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Floating Quick Zoom Controller Pill at bottom right
          Positioned(
            bottom: 24,
            right: 24,
            child: Material(
              color: Colors.transparent,
              elevation: 8,
              borderRadius: BorderRadius.circular(24),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove, color: Colors.white, size: 20),
                      tooltip: 'Zoom Out',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _zoom(0.8),
                    ),
                    Text(
                      '${(_currentScale * 100).round()}%',
                      style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add, color: Color(0xFFFFD700), size: 20),
                      tooltip: 'Zoom In',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _zoom(1.25),
                    ),
                    Container(height: 18, width: 1, color: Colors.white24),
                    IconButton(
                      icon: const Icon(Icons.restart_alt_rounded, color: Colors.white70, size: 18),
                      tooltip: 'Reset Zoom (100%)',
                      visualDensity: VisualDensity.compact,
                      onPressed: _resetZoom,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
