import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/player_model.dart';

class PlayerCardWidget extends StatelessWidget {
  final Player player;
  final int slNo;
  final bool isAuctionEligible;
  final bool isAdmin;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool>? onToggleAuctionEligibility;

  const PlayerCardWidget({
    super.key,
    required this.player,
    required this.slNo,
    this.isAuctionEligible = true,
    this.isAdmin = true,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.onToggleAuctionEligibility,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoryColor = player.category.color;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: categoryColor.withValues(alpha: 0.3),
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                theme.colorScheme.surface,
                categoryColor.withValues(alpha: 0.05),
              ],
            ),
          ),
          child: Column(
            children: [
              // Top Bar: Serial Number & Role Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // SL NO Badge
                    Row(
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
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Jersey #${player.jerseyNumber.trim().isEmpty ? '-' : player.jerseyNumber}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                    // Category & Auction Eligibility Badges
                    Row(
                      children: [
                        InkWell(
                          onTap: (isAdmin && onToggleAuctionEligibility != null)
                              ? () => onToggleAuctionEligibility!(!isAuctionEligible)
                              : null,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: isAuctionEligible ? Colors.teal.shade50 : Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isAuctionEligible ? Colors.teal.shade700 : Colors.amber.shade800,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isAuctionEligible ? Icons.how_to_vote_rounded : Icons.block_rounded,
                                  size: 13,
                                  color: isAuctionEligible ? Colors.teal.shade800 : Colors.amber.shade900,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isAuctionEligible ? 'In Auction' : 'Excluded',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isAuctionEligible ? Colors.teal.shade900 : Colors.amber.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildCategoryBadge(player.category),
                      ],
                    ),
                  ],
                ),
              ),

              // Main Player Card Body
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Player Photo
                    _buildAvatar(player),
                    const SizedBox(width: 14),

                    // Player Details
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            player.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 5),

                          // Place
                          Row(
                            children: [
                              Icon(Icons.location_on_outlined, size: 14, color: Colors.grey.shade600),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  player.place,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          // Club (if provided)
                          if (player.club != null && player.club!.trim().isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(Icons.shield_outlined, size: 14, color: Colors.indigo.shade400),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    player.club!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.indigo.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 8),

                          // Jersey Size & Phone
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _buildPill(
                                icon: Icons.checkroom_rounded,
                                label: 'Size: ${player.jerseySize.label}',
                                color: Colors.blueGrey,
                              ),
                              _buildPill(
                                icon: Icons.phone_outlined,
                                label: player.phoneNumber,
                                color: Colors.green,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    if (isAdmin) ...[
                      const SizedBox(width: 8),

                      // Action Buttons (Direct Edit & Delete)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Edit Button
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.edit_outlined, color: Colors.blue, size: 20),
                              tooltip: 'Edit Player',
                              constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                              padding: EdgeInsets.zero,
                              onPressed: onEdit,
                            ),
                          ),
                          const SizedBox(height: 6),
                          // Delete Button
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                              tooltip: 'Delete Player',
                              constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                              padding: EdgeInsets.zero,
                              onPressed: onDelete,
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right, color: Colors.grey, size: 22),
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

  Widget _buildAvatar(Player player) {
    if (player.photoBase64 != null && player.photoBase64!.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(player.photoBase64!);
        return Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: player.category.color, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 5,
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
        debugPrint('Error decoding photo: $e');
      }
    }

    // Default Initials Avatar
    final initials = player.name.trim().isNotEmpty
        ? player.name
            .trim()
            .split(' ')
            .take(2)
            .map((e) => e.isNotEmpty ? e[0] : '')
            .join()
            .toUpperCase()
        : 'C';

    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            player.category.color.shade400,
            player.category.color.shade800,
          ],
        ),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Center(
        child: Text(
          initials,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 19,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryBadge(PlayingCategory category) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: category.color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: category.color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(category.materialIcon, size: 13, color: category.color.shade800),
          const SizedBox(width: 4),
          Text(
            category.label,
            style: TextStyle(
              color: category.color.shade900,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPill({
    required IconData icon,
    required String label,
    required MaterialColor color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color.shade700),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color.shade800,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
