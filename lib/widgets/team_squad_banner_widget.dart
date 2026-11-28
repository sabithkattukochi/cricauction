import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/player_model.dart';
import '../models/squad_banner_settings.dart';
import '../models/team_auction_model.dart';
import '../models/tournament_model.dart';

class TeamSquadBannerWidget extends StatelessWidget {
  final TournamentInfo tournament;
  final AuctionTeam team;
  final SquadBannerDisplaySettings settings;
  final GlobalKey? repaintKey;

  const TeamSquadBannerWidget({
    super.key,
    required this.tournament,
    required this.team,
    required this.settings,
    this.repaintKey,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = settings.themeStyle != 'clean_light';
    final isGold = settings.themeStyle == 'golden_dark';

    // Theme Colors
    final bgColor = isGold
        ? const Color(0xFF141416)
        : (isDark ? const Color(0xFF072417) : Colors.white);
    final cardBg = isGold
        ? const Color(0xFF1F1F24)
        : (isDark ? const Color(0xFF0F3B25) : const Color(0xFFF7FBF8));
    final textColor = isDark ? Colors.white : Colors.black87;
    final subTextColor = isDark ? Colors.white70 : Colors.black54;
    final accentGold = const Color(0xFFFFD700);
    final borderColor = isGold
        ? accentGold.withValues(alpha: 0.4)
        : (isDark ? const Color(0xFF1D5A3A) : Colors.grey.shade300);

    return RepaintBoundary(
      key: repaintKey,
      child: Container(
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. Tournament Header Banner
            if (settings.showTournamentLogo)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isGold
                        ? [const Color(0xFF2B2615), const Color(0xFF18150C)]
                        : [const Color(0xFF0F5A38), const Color(0xFF093B24)],
                  ),
                  border: Border(bottom: BorderSide(color: accentGold.withValues(alpha: 0.6), width: 1.5)),
                ),
                child: Row(
                  children: [
                    _buildImageAvatar(tournament.logoBase64, size: 36, isGold: isGold),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (tournament.titleSponsor != null && tournament.titleSponsor!.isNotEmpty)
                            Text(
                              '${tournament.titleSponsor!.toUpperCase()} PRESENTS',
                              style: TextStyle(
                                color: accentGold.withValues(alpha: 0.85),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                            ),
                          Text(
                            tournament.name.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: accentGold,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            'OFFICIAL AUCTION SQUAD • ${tournament.venue}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: accentGold.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accentGold, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_rounded, size: 14, color: accentGold),
                          const SizedBox(width: 4),
                          Text(
                            'CERTIFIED',
                            style: TextStyle(
                              color: accentGold,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // 2. Team Showcase Section
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              decoration: BoxDecoration(
                color: isDark ? Colors.black.withValues(alpha: 0.25) : Colors.grey.shade100,
                border: Border(bottom: BorderSide(color: borderColor, width: 1)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      _buildImageAvatar(team.logoBase64, size: 56, isGold: true),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              team.name,
                              style: TextStyle(
                                color: textColor,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Squad Composition & Auction Portfolio',
                              style: TextStyle(color: subTextColor, fontSize: 12),
                            ),
                            if ((team.ownerName != null && team.ownerName!.isNotEmpty) ||
                                (team.iconPlayer != null && team.iconPlayer!.isNotEmpty))
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    if (team.ownerName != null && team.ownerName!.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: accentGold.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: accentGold.withValues(alpha: 0.4)),
                                        ),
                                        child: Text(
                                          '👑 Owner: ${team.ownerName}',
                                          style: TextStyle(color: accentGold, fontSize: 11, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    if (team.iconPlayer != null && team.iconPlayer!.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.deepOrange.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: Colors.deepOrange.withValues(alpha: 0.4)),
                                        ),
                                        child: Text(
                                          '⭐ Icon: ${team.iconPlayer}',
                                          style: const TextStyle(color: Colors.deepOrange, fontSize: 11, fontWeight: FontWeight.bold),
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
                  const SizedBox(height: 14),
                  // Financial Stats Bar
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor, width: 1),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceAround,
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _buildStatPill('PURSE', '₹${team.totalPurse.toInt()}', Icons.account_balance_wallet_outlined, Colors.blue),
                        _buildStatPill('SPENT', '₹${team.totalSpent.toInt()}', Icons.shopping_bag_outlined, Colors.orange),
                        _buildStatPill('BALANCE', '₹${team.balance.toInt()}', Icons.savings_outlined, Colors.green),
                        _buildStatPill('SQUAD', '${team.boughtPlayers.length}/${team.requiredPlayers}', Icons.groups_rounded, accentGold),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 3. Players Grid / Cards
            Padding(
              padding: const EdgeInsets.all(16),
              child: team.boughtPlayers.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Column(
                          children: [
                            Icon(Icons.sports_cricket_rounded, size: 48, color: subTextColor),
                            const SizedBox(height: 12),
                            Text(
                              'No players recruited for ${team.name} yet.',
                              style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Players bought during the auction will appear here automatically.',
                              style: TextStyle(color: subTextColor, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final crossAxisCount = width > 700 ? 3 : (width > 440 ? 2 : 1);

                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: team.boughtPlayers.length,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            mainAxisExtent: 168,
                          ),
                          itemBuilder: (context, index) {
                            final bought = team.boughtPlayers[index];
                            return _buildPlayerCard(
                              bought: bought,
                              slNo: index + 1,
                              cardBg: cardBg,
                              textColor: textColor,
                              subTextColor: subTextColor,
                              accentGold: accentGold,
                              borderColor: borderColor,
                              isDark: isDark,
                              isGold: isGold,
                            );
                          },
                        );
                      },
                    ),
            ),

            // Sponsors & Partners Banner Strip
            if ((tournament.titleSponsor != null && tournament.titleSponsor!.isNotEmpty) ||
                tournament.sponsors.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? Colors.black.withValues(alpha: 0.5) : const Color(0xFFF0F4F2),
                  border: Border(top: BorderSide(color: borderColor, width: 1)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.handshake_outlined, size: 14, color: Color(0xFFFFD700)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            if (tournament.titleSponsor != null && tournament.titleSponsor!.isNotEmpty) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFD700).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: const Color(0xFFFFD700), width: 0.8),
                                ),
                                child: Text(
                                  'TITLE SPONSOR: ${tournament.titleSponsor!.toUpperCase()}',
                                  style: const TextStyle(
                                    color: Color(0xFFFFD700),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            ...tournament.sponsors.map(
                              (s) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text(
                                  '${s.name.toUpperCase()} (${s.category.toUpperCase()})',
                                  style: TextStyle(
                                    color: subTextColor,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                  ),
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

            // 4. Poster Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? Colors.black.withValues(alpha: 0.35) : Colors.grey.shade200,
                border: Border(top: BorderSide(color: borderColor, width: 1)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.sports_cricket_rounded, size: 14, color: accentGold),
                      const SizedBox(width: 6),
                      Text(
                        'Powered by Cricket Auction Platform',
                        style: TextStyle(color: subTextColor, fontSize: 10, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  Text(
                    '${team.boughtPlayers.length} Players Recruited',
                    style: TextStyle(color: accentGold, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatPill(String label, String value, IconData icon, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: const TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
            Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: color)),
          ],
        ),
      ],
    );
  }

  Widget _buildPlayerCard({
    required BoughtPlayerInfo bought,
    required int slNo,
    required Color cardBg,
    required Color textColor,
    required Color subTextColor,
    required Color accentGold,
    required Color borderColor,
    required bool isDark,
    required bool isGold,
  }) {
    final player = bought.player;
    final bidAmount = bought.bidAmount;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Photo + Name + Sl No + Role Badges
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Player Photo (if toggled)
              if (settings.showPhoto) ...[
                _buildPlayerAvatar(player, size: 48),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (settings.showName)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              player.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (bought.squadRole != null) ...[
                            const SizedBox(width: 4),
                            _buildSquadRoleChip(bought.squadRole!, isGold: isGold),
                          ],
                          if (bought.isDirectDraft) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade800,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: const Text(
                                'DRAFT',
                                style: TextStyle(color: Colors.white, fontSize: 7.5, fontWeight: FontWeight.w900),
                              ),
                            ),
                          ],
                        ],
                      ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '#$slNo',
                            style: TextStyle(color: accentGold, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (settings.showJerseyNumber) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: Colors.teal.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'J#${player.jerseyNumber}',
                              style: const TextStyle(color: Colors.tealAccent, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                        if (settings.showJerseySize) ...[
                          const SizedBox(width: 4),
                          Text(
                            '[${player.jerseySize.shortCode}]',
                            style: TextStyle(color: subTextColor, fontSize: 10),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const Spacer(),

          // Middle row: Category & Place
          Row(
            children: [
              if (settings.showCategory)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: player.category.color.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: player.category.color.withValues(alpha: 0.6), width: 1),
                  ),
                  child: Text(
                    '${player.category.icon} ${player.category.label.toUpperCase()}',
                    style: TextStyle(
                      color: isDark ? player.category.color.shade200 : player.category.color.shade800,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              if (settings.showPlace)
                Expanded(
                  child: Row(
                    children: [
                      Icon(Icons.location_on_outlined, size: 12, color: subTextColor),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          player.place,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: subTextColor, fontSize: 10),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          if (settings.showClub && player.club != null && player.club!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.shield_outlined, size: 11, color: subTextColor),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    player.club!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subTextColor, fontSize: 9.5),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 6),

          // Bottom Sold Amount Bar
          if (settings.showSoldAmount)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFD48B00).withValues(alpha: 0.25),
                    const Color(0xFFFFD700).withValues(alpha: 0.15),
                  ],
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.5), width: 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'SOLD FOR',
                    style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 0.5),
                  ),
                  Text(
                    '₹${bidAmount.toInt()}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: isDark ? const Color(0xFFFFD700) : const Color(0xFF996500),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPlayerAvatar(Player player, {required double size}) {
    if (player.photoBase64 != null && player.photoBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(player.photoBase64!);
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
        debugPrint('Player avatar error: $e');
      }
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: player.category.color.withValues(alpha: 0.2),
        border: Border.all(color: player.category.color, width: 1.5),
      ),
      child: Center(
        child: Text(player.category.icon, style: TextStyle(fontSize: size * 0.45)),
      ),
    );
  }

  Widget _buildImageAvatar(String? base64String, {required double size, required bool isGold}) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(base64String);
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 2),
            image: DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
          ),
        );
      } catch (e) {
        debugPrint('Avatar decode error: $e');
      }
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFFFD700).withValues(alpha: 0.2),
        border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
      ),
      child: Center(
        child: Icon(Icons.shield_rounded, size: size * 0.55, color: const Color(0xFFFFD700)),
      ),
    );
  }

  Widget _buildSquadRoleChip(String role, {required bool isGold}) {
    Color bg;
    Color fg;
    String label;
    IconData icon;

    switch (role.toLowerCase()) {
      case 'captain':
        bg = const Color(0xFFFFD700);
        fg = Colors.black87;
        label = 'C';
        icon = Icons.star_rounded;
        break;
      case 'vice_captain':
        bg = Colors.lightBlue.shade300;
        fg = Colors.black87;
        label = 'VC';
        icon = Icons.shield_rounded;
        break;
      case 'icon':
        bg = Colors.purpleAccent.shade400;
        fg = Colors.white;
        label = 'ICON';
        icon = Icons.auto_awesome_rounded;
        break;
      default:
        return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(
            color: bg.withValues(alpha: 0.35),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 8.5, color: fg),
          const SizedBox(width: 2),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 8.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
