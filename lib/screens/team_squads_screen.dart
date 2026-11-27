import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../models/squad_banner_settings.dart';
import '../models/team_auction_model.dart';
import '../services/download/download_helper.dart';
import '../services/pdf_generator_service.dart';
import '../services/player_storage_service.dart';
import '../widgets/team_squad_banner_widget.dart';

class TeamSquadsScreen extends StatefulWidget {
  final PlayerStorageService storage;
  final bool isSpectator;
  final String? initialTeamId;

  const TeamSquadsScreen({
    super.key,
    required this.storage,
    this.isSpectator = false,
    this.initialTeamId,
  });

  @override
  State<TeamSquadsScreen> createState() => _TeamSquadsScreenState();
}

class _TeamSquadsScreenState extends State<TeamSquadsScreen> {
  final GlobalKey _bannerRepaintKey = GlobalKey();
  String? _selectedTeamId;
  SquadBannerDisplaySettings _bannerSettings = const SquadBannerDisplaySettings();
  bool _isExportingImage = false;
  bool _isExportingPdf = false;

  @override
  void initState() {
    super.initState();
    final teams = widget.storage.teams;
    if (widget.initialTeamId != null && teams.any((t) => t.id == widget.initialTeamId)) {
      _selectedTeamId = widget.initialTeamId;
    } else if (teams.isNotEmpty) {
      _selectedTeamId = teams.first.id;
    }
  }

  AuctionTeam? _getSelectedTeam() {
    final teams = widget.storage.teams;
    if (teams.isEmpty) return null;
    return teams.firstWhere(
      (t) => t.id == _selectedTeamId,
      orElse: () => teams.first,
    );
  }

  Future<void> _downloadBannerAsImage(AuctionTeam team) async {
    setState(() => _isExportingImage = true);
    try {
      // Find the render object
      final boundary = _bannerRepaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Banner preview not ready for image capture.');
      }

      // Capture at 2.5x pixel ratio for high definition clarity
      final ui.Image image = await boundary.toImage(pixelRatio: 2.5);
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('Failed to encode image to PNG.');
      }

      final pngBytes = byteData.buffer.asUint8List();
      final cleanTeamName = team.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
      final filename = '${cleanTeamName}_squad_banner.png';

      DownloadHelperImpl.saveFile(
        bytes: pngBytes,
        filename: filename,
        mimeType: 'image/png',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(child: Text('Downloaded High-Res Squad Banner: $filename')),
              ],
            ),
            backgroundColor: const Color(0xFF0F5A38),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error downloading banner image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to export banner image: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingImage = false);
    }
  }

  void _downloadSquadPdf(AuctionTeam team) {
    setState(() => _isExportingPdf = true);
    try {
      final pdfBytes = PdfGeneratorService.generateTeamSquadPdf(
        tournament: widget.storage.tournament,
        team: team,
        settings: _bannerSettings,
      );

      final cleanTeamName = team.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
      final filename = '${cleanTeamName}_official_squad.pdf';

      DownloadHelperImpl.saveFile(
        bytes: pdfBytes,
        filename: filename,
        mimeType: 'application/pdf',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text('Downloaded Official Squad PDF: $filename')),
            ],
          ),
          backgroundColor: const Color(0xFF0F5A38),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      debugPrint('Error generating squad PDF: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to generate squad PDF: $e'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      setState(() => _isExportingPdf = false);
    }
  }

  void _shareWhatsAppSquadSummary(AuctionTeam team) {
    final t = widget.storage.tournament;
    final buffer = StringBuffer();
    buffer.writeln('🏏 *${team.name.toUpperCase()}* - OFFICIAL SQUAD');
    buffer.writeln('🏆 *Tournament:* ${t.name}');
    buffer.writeln('📍 *Venue:* ${t.venue}');
    buffer.writeln('💰 *Total Purse:* ₹${team.totalPurse.toInt()} | *Spent:* ₹${team.totalSpent.toInt()} | *Balance:* ₹${team.balance.toInt()}');
    buffer.writeln('👥 *Squad Size:* ${team.boughtPlayers.length}/${team.requiredPlayers} players');
    buffer.writeln('');
    buffer.writeln('📋 *PLAYERS RECRUITED:*');

    for (int i = 0; i < team.boughtPlayers.length; i++) {
      final b = team.boughtPlayers[i];
      final p = b.player;
      final clubStr = (p.club != null && p.club!.isNotEmpty) ? ' (${p.club})' : '';
      buffer.writeln(
        '#${i + 1}. *${p.name}* | [${p.category.shortCode}] ${p.category.label} | ₹${b.bidAmount.toInt()} | J#${p.jerseyNumber} | ${p.place}$clubStr',
      );
    }

    if (team.boughtPlayers.isEmpty) {
      buffer.writeln('(No players recruited yet)');
    }

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Squad summary formatted and copied to clipboard for WhatsApp!'),
        backgroundColor: Colors.teal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showCustomizeOptionsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            height: MediaQuery.of(context).size.height * 0.75,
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
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Icon(Icons.tune_rounded, color: Color(0xFF0F5A38)),
                    SizedBox(width: 8),
                    Text(
                      'Squad Banner Customization',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const Text(
                  'Select what details appear on your team squad posters and downloads',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    children: [
                      const SizedBox(height: 12),
                      const Text(
                        'POSTER THEME STYLE',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildThemeOption(
                            label: 'Classic Green',
                            styleKey: 'classic_green',
                            color: const Color(0xFF0F5A38),
                            isSelected: _bannerSettings.themeStyle == 'classic_green',
                            onTap: () {
                              setState(() => _bannerSettings = _bannerSettings.copyWith(themeStyle: 'classic_green'));
                              setSheetState(() {});
                            },
                          ),
                          const SizedBox(width: 8),
                          _buildThemeOption(
                            label: 'Golden Dark',
                            styleKey: 'golden_dark',
                            color: const Color(0xFF1F1F24),
                            isSelected: _bannerSettings.themeStyle == 'golden_dark',
                            onTap: () {
                              setState(() => _bannerSettings = _bannerSettings.copyWith(themeStyle: 'golden_dark'));
                              setSheetState(() {});
                            },
                          ),
                          const SizedBox(width: 8),
                          _buildThemeOption(
                            label: 'Clean Light',
                            styleKey: 'clean_light',
                            color: Colors.white,
                            isSelected: _bannerSettings.themeStyle == 'clean_light',
                            onTap: () {
                              setState(() => _bannerSettings = _bannerSettings.copyWith(themeStyle: 'clean_light'));
                              setSheetState(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'DISPLAY FIELD TOGGLES',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 6),
                      _buildSwitchTile(
                        title: 'Player Photo',
                        subtitle: 'Show player profile picture or avatar circle',
                        value: _bannerSettings.showPhoto,
                        icon: Icons.photo_camera_rounded,
                        onChanged: (val) {
                          setState(() => _bannerSettings = _bannerSettings.copyWith(showPhoto: val));
                          setSheetState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: 'Player Full Name',
                        subtitle: 'Display registered player name',
                        value: _bannerSettings.showName,
                        icon: Icons.person_rounded,
                        onChanged: (val) {
                          setState(() => _bannerSettings = _bannerSettings.copyWith(showName: val));
                          setSheetState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: 'Sold Price / Amount',
                        subtitle: 'Display winning auction bid (e.g. ₹25,000)',
                        value: _bannerSettings.showSoldAmount,
                        icon: Icons.monetization_on_rounded,
                        onChanged: (val) {
                          setState(() => _bannerSettings = _bannerSettings.copyWith(showSoldAmount: val));
                          setSheetState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: 'Category / Playing Role',
                        subtitle: 'Show Batter, Bowler, Allrounder, WK with color badge',
                        value: _bannerSettings.showCategory,
                        icon: Icons.sports_cricket_rounded,
                        onChanged: (val) {
                          setState(() => _bannerSettings = _bannerSettings.copyWith(showCategory: val));
                          setSheetState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: 'Hometown / Place',
                        subtitle: 'Show hometown city or locality',
                        value: _bannerSettings.showPlace,
                        icon: Icons.location_on_rounded,
                        onChanged: (val) {
                          setState(() => _bannerSettings = _bannerSettings.copyWith(showPlace: val));
                          setSheetState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: 'Jersey Kit Number',
                        subtitle: 'Display player kit jersey number (e.g. J#18)',
                        value: _bannerSettings.showJerseyNumber,
                        icon: Icons.tag_rounded,
                        onChanged: (val) {
                          setState(() => _bannerSettings = _bannerSettings.copyWith(showJerseyNumber: val));
                          setSheetState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: 'Jersey Size',
                        subtitle: 'Display kit size (S, M, L, XL, etc.)',
                        value: _bannerSettings.showJerseySize,
                        icon: Icons.straighten_rounded,
                        onChanged: (val) {
                          setState(() => _bannerSettings = _bannerSettings.copyWith(showJerseySize: val));
                          setSheetState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: 'Club / Academy',
                        subtitle: 'Show affiliated sports club',
                        value: _bannerSettings.showClub,
                        icon: Icons.shield_rounded,
                        onChanged: (val) {
                          setState(() => _bannerSettings = _bannerSettings.copyWith(showClub: val));
                          setSheetState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: 'Tournament Branding Header',
                        subtitle: 'Display tournament logo and official accreditation',
                        value: _bannerSettings.showTournamentLogo,
                        icon: Icons.emoji_events_rounded,
                        onChanged: (val) {
                          setState(() => _bannerSettings = _bannerSettings.copyWith(showTournamentLogo: val));
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F5A38),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Apply Customizations', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildThemeOption({
    required String label,
    required String styleKey,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? const Color(0xFFFFD700) : Colors.grey.shade400,
              width: isSelected ? 2.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.palette_outlined,
                size: 16,
                color: styleKey == 'clean_light' ? Colors.black87 : const Color(0xFFFFD700),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: styleKey == 'clean_light' ? Colors.black87 : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required IconData icon,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile.adaptive(
      secondary: Icon(icon, color: const Color(0xFF0F5A38)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      value: value,
      activeColor: const Color(0xFF0F5A38),
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
    );
  }

  void _copyPublicSpectatorLink() {
    final spectatorUrl = widget.storage.cloudService.getPublicSpectatorUrl();
    Clipboard.setData(ClipboardData(text: spectatorUrl));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.link_rounded, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text('Copied Public Spectator Link:\n$spectatorUrl')),
          ],
        ),
        backgroundColor: const Color(0xFF0F5A38),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.storage,
      builder: (context, _) {
        final teams = widget.storage.teams;
        final tournament = widget.storage.tournament;
        final selectedTeam = _getSelectedTeam();

        return Scaffold(
          backgroundColor: const Color(0xFF072417), // Deep Stadium Green
          appBar: AppBar(
            backgroundColor: const Color(0xFF0F5A38),
            title: Row(
              children: [
                _buildTournamentThumb(tournament.logoBase64),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Team Squads & Banners',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        widget.isSpectator ? 'Live Viewer Mode • Non-Editable' : '${teams.length} Teams Registered',
                        style: const TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.tune_rounded),
                tooltip: 'Banner Customization',
                onPressed: _showCustomizeOptionsSheet,
              ),
              IconButton(
                icon: const Icon(Icons.link_rounded),
                tooltip: 'Copy Public Spectator Link',
                onPressed: _copyPublicSpectatorLink,
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                // 1. Spectator Read-Only Ribbon (if in spectator mode)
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
                          'SPECTATOR LIVE VIEW • OFFICIAL READ-ONLY SQUAD FEED',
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

                // 2. Team Selector Horizontal Ribbon
                if (teams.isNotEmpty)
                  Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF093723),
                      border: Border(bottom: BorderSide(color: Colors.black.withValues(alpha: 0.3))),
                    ),
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: teams.length,
                      itemBuilder: (context, index) {
                        final team = teams[index];
                        final isSelected = team.id == selectedTeam?.id;

                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            onTap: () => setState(() => _selectedTeamId = team.id),
                            borderRadius: BorderRadius.circular(30),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xFFFFD700) : const Color(0xFF072417),
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: isSelected ? const Color(0xFFFFD700) : const Color(0xFF1D5A3A),
                                  width: isSelected ? 2 : 1,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.3),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildTeamSmallThumb(team.logoBase64, isSelected: isSelected),
                                  const SizedBox(width: 8),
                                  Text(
                                    team.name,
                                    style: TextStyle(
                                      color: isSelected ? Colors.black87 : Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isSelected ? Colors.black87 : Colors.white24,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${team.boughtPlayers.length}/${team.requiredPlayers}',
                                      style: TextStyle(
                                        color: isSelected ? const Color(0xFFFFD700) : Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                // 3. Share & Action Toolbar
                if (selectedTeam != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F3B25),
                      border: Border(bottom: BorderSide(color: Colors.black.withValues(alpha: 0.2))),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          // Download Image Button
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFFD700),
                              foregroundColor: Colors.black87,
                              visualDensity: VisualDensity.compact,
                              elevation: 2,
                            ),
                            icon: _isExportingImage
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black87))
                                : const Icon(Icons.image_rounded, size: 16),
                            label: const Text('Download Banner Image', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            onPressed: _isExportingImage ? null : () => _downloadBannerAsImage(selectedTeam),
                          ),
                          const SizedBox(width: 8),

                          // Download PDF Button
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F5A38),
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFFFFD700), width: 1),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: _isExportingPdf
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.picture_as_pdf_rounded, size: 16),
                            label: const Text('Download Squad PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            onPressed: _isExportingPdf ? null : () => _downloadSquadPdf(selectedTeam),
                          ),
                          const SizedBox(width: 8),

                          // Share WhatsApp Summary
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.tealAccent,
                              side: const BorderSide(color: Colors.tealAccent),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.share_rounded, size: 16),
                            label: const Text('WhatsApp Roster', style: TextStyle(fontSize: 12)),
                            onPressed: () => _shareWhatsAppSquadSummary(selectedTeam),
                          ),
                        ],
                      ),
                    ),
                  ),

                // 4. Main Scrollable Banner Poster Display
                Expanded(
                  child: selectedTeam == null
                      ? const Center(
                          child: Text(
                            'No teams available.',
                            style: TextStyle(color: Colors.white70),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 880),
                              child: TeamSquadBannerWidget(
                                tournament: tournament,
                                team: selectedTeam,
                                settings: _bannerSettings,
                                repaintKey: _bannerRepaintKey,
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTournamentThumb(String? base64String) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final bytes = base64Decode(base64String);
        return Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
            image: DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
          ),
        );
      } catch (e) {
        debugPrint('Tournament thumb error: $e');
      }
    }
    return const Icon(Icons.sports_cricket_rounded, size: 24, color: Color(0xFFFFD700));
  }

  Widget _buildTeamSmallThumb(String? base64String, {required bool isSelected}) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final bytes = base64Decode(base64String);
        return Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            image: DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
          ),
        );
      } catch (e) {
        debugPrint('Team small thumb error: $e');
      }
    }
    return Icon(
      Icons.shield_rounded,
      size: 18,
      color: isSelected ? Colors.black87 : const Color(0xFFFFD700),
    );
  }
}
