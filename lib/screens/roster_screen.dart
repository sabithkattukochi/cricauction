import 'package:flutter/material.dart';
import '../models/player_model.dart';
import '../services/player_storage_service.dart';
import '../widgets/admin_login_dialog.dart';
import '../widgets/export_roster_dialog.dart';
import '../widgets/player_card_widget.dart';
import '../widgets/player_detail_dialog.dart';
import '../widgets/tournament_banner_widget.dart';
import '../widgets/tournament_stats_sheet.dart';
import 'registration_screen.dart';

class RosterScreen extends StatefulWidget {
  final PlayerStorageService storage;
  final VoidCallback onAddNewPlayer;
  final VoidCallback? onOpenAuctionWheel;

  const RosterScreen({
    super.key,
    required this.storage,
    required this.onAddNewPlayer,
    this.onOpenAuctionWheel,
  });

  @override
  State<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends State<RosterScreen> {
  String _searchQuery = '';
  PlayingCategory? _selectedFilter;
  String _sortBy = 'slNo'; // 'slNo', 'recent', 'name', 'number'
  String _auctionFilter = 'all'; // 'all', 'inAuction', 'excluded'

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.storage,
      builder: (context, _) {
        if (widget.storage.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        final allPlayers = widget.storage.players;
        final filteredPlayers = _filterAndSort(allPlayers);

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                // Tournament Details & Logo Banner
                TournamentBannerWidget(storage: widget.storage),

                // Search & Filter Header
                _buildHeader(allPlayers.length),

                // Category Filter Pills
                _buildCategoryFilters(),

                // Players List with SL NO
                Expanded(
                  child: filteredPlayers.isEmpty
                      ? _buildEmptyState(allPlayers.isEmpty)
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 80, top: 4),
                          itemCount: filteredPlayers.length,
                          itemBuilder: (ctx, index) {
                            final player = filteredPlayers[index];
                            final slNo = widget.storage.getPlayerSlNo(player);
                            final isAuctionEligible = widget.storage.isPlayerIncludedInAuction(player.id);
                            final isAdmin = widget.storage.isAdminLoggedIn;

                            return PlayerCardWidget(
                              player: player,
                              slNo: slNo,
                              isAuctionEligible: isAuctionEligible,
                              isAdmin: isAdmin,
                              onTap: () => _showPlayerDetails(player),
                              onEdit: () => _editPlayer(player),
                              onDelete: () => _confirmDelete(player),
                              onToggleAuctionEligibility: (newVal) async {
                                await widget.storage.setPlayerAuctionInclusion(player.id, newVal);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Row(
                                        children: [
                                          Icon(
                                            newVal ? Icons.check_circle_rounded : Icons.block_rounded,
                                            color: newVal ? Colors.greenAccent : Colors.amberAccent,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              newVal
                                                  ? '${player.name} added to Auction Pool!'
                                                  : '${player.name} unselected / excluded from Auction!',
                                            ),
                                          ),
                                        ],
                                      ),
                                      duration: const Duration(seconds: 2),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: const Color(0xFF0F5A38),
            foregroundColor: Colors.white,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Add Player', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: widget.onAddNewPlayer,
          ),
        );
      },
    );
  }

  Widget _buildHeader(int totalCount) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      color: Colors.white,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Squad Roster',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '$totalCount registered • ${widget.storage.totalIncludedAuctionPlayersCount} in auction${widget.storage.excludedPlayerIds.isNotEmpty ? " • ${widget.storage.excludedPlayerIds.length} unselected" : ""}',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    ),
                  ],
                ),
              ),
              // Manage Auction Pool button (Select / Unselect Players - Admin Only)
              if (widget.storage.isAdminLoggedIn)
                IconButton(
                  icon: const Icon(Icons.playlist_add_check_circle_outlined, color: Color(0xFF0F5A38)),
                  tooltip: 'Manage Auction Pool (Select / Unselect Players)',
                  onPressed: () => _showAuctionPoolManagerModal(context),
                ),
              // Kit Stats button
              IconButton(
                icon: const Icon(Icons.analytics_outlined, color: Color(0xFF0F5A38)),
                tooltip: 'Jersey & Category Stats',
                onPressed: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (ctx) => TournamentStatsSheet(storage: widget.storage),
                  );
                },
              ),
              // Export / Share Roster button
              IconButton(
                icon: const Icon(Icons.share_outlined, color: Color(0xFF0F5A38)),
                tooltip: 'Export & Share Roster (WhatsApp / CSV / PDF)',
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (ctx) => ExportRosterDialog(storage: widget.storage),
                  );
                },
              ),
              // Auction Spinning Wheel button
              if (widget.onOpenAuctionWheel != null)
                IconButton(
                  icon: const Icon(Icons.pie_chart_outline_rounded, color: Color(0xFFD48B00)),
                  tooltip: 'Player Auction Spinning Wheel',
                  onPressed: widget.onOpenAuctionWheel,
                ),
              // Sort menu
              PopupMenuButton<String>(
                icon: const Icon(Icons.sort_rounded),
                tooltip: 'Sort Roster by',
                onSelected: (val) {
                  setState(() => _sortBy = val);
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'slNo',
                    child: Row(
                      children: [
                        Icon(Icons.format_list_numbered_rounded, size: 18, color: _sortBy == 'slNo' ? const Color(0xFF0F5A38) : null),
                        const SizedBox(width: 8),
                        Text('Serial Number (Sl No. 1, 2...)', style: TextStyle(fontWeight: _sortBy == 'slNo' ? FontWeight.bold : FontWeight.normal)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'recent',
                    child: Row(
                      children: [
                        Icon(Icons.access_time, size: 18, color: _sortBy == 'recent' ? const Color(0xFF0F5A38) : null),
                        const SizedBox(width: 8),
                        Text('Recent Registrations', style: TextStyle(fontWeight: _sortBy == 'recent' ? FontWeight.bold : FontWeight.normal)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'name',
                    child: Row(
                      children: [
                        Icon(Icons.sort_by_alpha, size: 18, color: _sortBy == 'name' ? const Color(0xFF0F5A38) : null),
                        const SizedBox(width: 8),
                        Text('Player Name (A-Z)', style: TextStyle(fontWeight: _sortBy == 'name' ? FontWeight.bold : FontWeight.normal)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'number',
                    child: Row(
                      children: [
                        Icon(Icons.pin, size: 18, color: _sortBy == 'number' ? const Color(0xFF0F5A38) : null),
                        const SizedBox(width: 8),
                        Text('Jersey Number', style: TextStyle(fontWeight: _sortBy == 'number' ? FontWeight.bold : FontWeight.normal)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Search Field
          TextField(
            onChanged: (val) => setState(() => _searchQuery = val.trim()),
            decoration: InputDecoration(
              hintText: 'Search by Sl No (#1), name, place, club, jersey...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
              filled: true,
              fillColor: Colors.grey.shade100,
              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryFilters() {
    final includedCount = widget.storage.totalIncludedAuctionPlayersCount;
    final excludedCount = widget.storage.excludedPlayerIds.length;

    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(vertical: 4),
      color: Colors.white,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [
          _buildFilterChip(
            label: 'All Roles',
            iconData: Icons.sports_cricket_rounded,
            isSelected: _selectedFilter == null && _auctionFilter == 'all',
            onSelected: () => setState(() {
              _selectedFilter = null;
              _auctionFilter = 'all';
            }),
          ),
          _buildFilterChip(
            label: 'In Auction ($includedCount)',
            iconData: Icons.how_to_vote_rounded,
            isSelected: _auctionFilter == 'inAuction',
            color: Colors.teal,
            onSelected: () => setState(() {
              _auctionFilter = _auctionFilter == 'inAuction' ? 'all' : 'inAuction';
            }),
          ),
          if (excludedCount > 0)
            _buildFilterChip(
              label: 'Unselected / Excluded ($excludedCount)',
              iconData: Icons.block_rounded,
              isSelected: _auctionFilter == 'excluded',
              color: Colors.amber,
              onSelected: () => setState(() {
                _auctionFilter = _auctionFilter == 'excluded' ? 'all' : 'excluded';
              }),
            ),
          const VerticalDivider(width: 16, indent: 6, endIndent: 6),
          ...PlayingCategory.values.map(
            (cat) => _buildFilterChip(
              label: cat.label,
              iconData: cat.materialIcon,
              isSelected: _selectedFilter == cat,
              color: cat.color,
              onSelected: () => setState(() => _selectedFilter = _selectedFilter == cat ? null : cat),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required IconData iconData,
    required bool isSelected,
    MaterialColor? color,
    required VoidCallback onSelected,
  }) {
    final activeColor = color ?? Colors.teal;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        avatar: Icon(
          iconData,
          size: 15,
          color: isSelected ? activeColor.shade900 : activeColor.shade700,
        ),
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => onSelected(),
        selectedColor: activeColor.shade100,
        backgroundColor: Colors.grey.shade100,
        labelStyle: TextStyle(
          color: isSelected ? activeColor.shade900 : Colors.black87,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 12,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected ? activeColor.shade400 : Colors.transparent,
          ),
        ),
      ),
    );
  }

  List<Player> _filterAndSort(List<Player> players) {
    var result = players.where((p) {
      if (_selectedFilter != null && p.category != _selectedFilter) {
        return false;
      }
      if (_auctionFilter == 'inAuction' && widget.storage.isPlayerExcludedFromAuction(p.id)) {
        return false;
      }
      if (_auctionFilter == 'excluded' && !widget.storage.isPlayerExcludedFromAuction(p.id)) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final slNo = widget.storage.getPlayerSlNo(p).toString();
        final matchSl = slNo == query || '#$slNo' == query || 'sl $slNo' == query;
        final matchName = p.name.toLowerCase().contains(query);
        final matchPlace = p.place.toLowerCase().contains(query);
        final matchClub = p.club?.toLowerCase().contains(query) ?? false;
        final matchJersey = p.jerseyNumber.toLowerCase().contains(query);
        final matchPhone = p.phoneNumber.contains(query);
        return matchSl || matchName || matchPlace || matchClub || matchJersey || matchPhone;
      }
      return true;
    }).toList();

    if (_sortBy == 'name') {
      result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (_sortBy == 'number') {
      result.sort((a, b) {
        final numA = int.tryParse(a.jerseyNumber) ?? 9999;
        final numB = int.tryParse(b.jerseyNumber) ?? 9999;
        return numA.compareTo(numB);
      });
    } else if (_sortBy == 'recent') {
      // most recently registered first
      result.sort((a, b) => b.registeredAt.compareTo(a.registeredAt));
    } else {
      // default: by chronological Sl No (1, 2, 3...)
      result.sort((a, b) => a.registeredAt.compareTo(b.registeredAt));
    }

    return result;
  }

  Widget _buildEmptyState(bool isCompletelyEmpty) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF0F5A38).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.sports_cricket_outlined,
                size: 64,
                color: Color(0xFF0F5A38),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isCompletelyEmpty ? 'No Players Registered Yet' : 'No Matching Players Found',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              isCompletelyEmpty
                  ? 'Start by registering your tournament squad players with photo, role, and jersey number.'
                  : 'Try clearing your search query or switching role filter tabs.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 20),
            if (isCompletelyEmpty)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F5A38),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Register First Player'),
                onPressed: widget.onAddNewPlayer,
              )
            else
              TextButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Reset Filters'),
                onPressed: () => setState(() {
                  _searchQuery = '';
                  _selectedFilter = null;
                }),
              ),
          ],
        ),
      ),
    );
  }

  void _showPlayerDetails(Player player) {
    showDialog(
      context: context,
      builder: (ctx) => PlayerDetailDialog(
        player: player,
        slNo: widget.storage.getPlayerSlNo(player),
        tournament: widget.storage.tournament,
        isAdmin: widget.storage.isAdminLoggedIn,
        onEdit: () {
          _editPlayer(player);
        },
        onDelete: () {
          _confirmDelete(player);
        },
      ),
    );
  }

  void _editPlayer(Player player) {
    if (!widget.storage.isAdminLoggedIn) {
      AdminLoginDialog.show(context, widget.storage).then((unlocked) {
        if (unlocked == true && mounted) {
          _editPlayer(player);
        }
      });
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => RegistrationScreen(
          storage: widget.storage,
          initialPlayer: player,
        ),
      ),
    );
  }

  void _confirmDelete(Player player) {
    if (!widget.storage.isAdminLoggedIn) {
      AdminLoginDialog.show(context, widget.storage).then((unlocked) {
        if (unlocked == true && mounted) {
          _confirmDelete(player);
        }
      });
      return;
    }

    final slNo = widget.storage.getPlayerSlNo(player);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red),
            const SizedBox(width: 8),
            Text('Delete Player Sl No. #$slNo?'),
          ],
        ),
        content: Text('Are you sure you want to remove ${player.name} (Jersey #${player.jerseyNumber}) from the tournament roster?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.storage.deletePlayer(player.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${player.name} (Sl No. #$slNo) removed from roster'),
                  backgroundColor: Colors.red.shade700,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showAuctionPoolManagerModal(BuildContext context) {
    if (!widget.storage.isAdminLoggedIn) {
      AdminLoginDialog.show(context, widget.storage).then((unlocked) {
        if (unlocked == true && mounted) {
          _showAuctionPoolManagerModal(this.context);
        }
      });
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setModalState) {
          final allPlayers = widget.storage.players;
          final total = allPlayers.length;
          final includedCount = widget.storage.totalIncludedAuctionPlayersCount;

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

                // Title row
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
                              color: const Color(0xFF0F5A38).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.playlist_add_check_circle_outlined, color: Color(0xFF0F5A38), size: 24),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Auction Pool Selection', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                              Text(
                                '$includedCount of $total players selected for wheel',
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
                const SizedBox(height: 14),
                const Divider(height: 1),

                // Quick Bulk Select Buttons
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F5A38),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.check_box_outlined, size: 18),
                          label: Text('Select All ($total)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          onPressed: () async {
                            await widget.storage.setAllPlayersAuctionInclusion(true);
                            setModalState(() {});
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red.shade700,
                            side: BorderSide(color: Colors.red.shade300),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.disabled_by_default_outlined, size: 18),
                          label: const Text('Unselect All', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          onPressed: () async {
                            await widget.storage.setAllPlayersAuctionInclusion(false);
                            setModalState(() {});
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // Player List with Checkboxes
                Expanded(
                  child: allPlayers.isEmpty
                      ? const Center(child: Text('No players registered yet.'))
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: allPlayers.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (c, idx) {
                            final p = allPlayers[idx];
                            final slNo = widget.storage.getPlayerSlNo(p);
                            final isIncluded = widget.storage.isPlayerIncludedInAuction(p.id);

                            return CheckboxListTile(
                              value: isIncluded,
                              activeColor: const Color(0xFF0F5A38),
                              dense: true,
                              secondary: CircleAvatar(
                                radius: 20,
                                backgroundColor: p.category.color.shade100,
                                child: Text('#$slNo', style: TextStyle(fontWeight: FontWeight.bold, color: p.category.color.shade900, fontSize: 12)),
                              ),
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        decoration: isIncluded ? null : TextDecoration.lineThrough,
                                        color: isIncluded ? Colors.black87 : Colors.grey.shade500,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isIncluded ? Colors.teal.shade50 : Colors.amber.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: isIncluded ? Colors.teal.shade300 : Colors.amber.shade300),
                                    ),
                                    child: Text(
                                      isIncluded ? 'In Pool' : 'Unselected',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isIncluded ? Colors.teal.shade800 : Colors.amber.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: Text(
                                '${p.category.label} • ${p.place} • Kit #${p.jerseyNumber}',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                              onChanged: (val) async {
                                if (val != null) {
                                  await widget.storage.setPlayerAuctionInclusion(p.id, val);
                                  setModalState(() {});
                                }
                              },
                            );
                          },
                        ),
                ),

                // Bottom Close button
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0F5A38),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text('Save & Done ($includedCount in Auction)', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
