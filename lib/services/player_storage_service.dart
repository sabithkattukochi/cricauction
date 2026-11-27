import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/auction_display_settings.dart';
import '../models/player_model.dart';
import '../models/team_auction_model.dart';
import '../models/tournament_model.dart';
import 'cloud_database_service.dart';

class PlayerStorageService extends ChangeNotifier {
  static const String _storageKey = 'cricket_registered_players_v1';
  static const String _tournamentKey = 'cricket_tournament_info_v1';
  static const String _teamsKey = 'cricket_auction_teams_v1';
  static const String _unsoldKey = 'cricket_auction_unsold_v1';
  static const String _excludedKey = 'cricket_auction_excluded_v1';
  static const String _displaySettingsKey = 'cricket_auction_display_settings_v1';
  static const String _adminPinKey = 'cricket_admin_pin_v1';
  static const String _adminSessionKey = 'cricket_admin_session_v1';

  final CloudDatabaseService cloudService = CloudDatabaseService();

  List<Player> _players = [];
  TournamentInfo _tournament = TournamentInfo.defaultTournament();
  List<AuctionTeam> _teams = AuctionTeam.defaultTeams();
  List<String> _unsoldPlayerIds = [];
  List<String> _excludedPlayerIds = [];
  PostSpinDisplaySettings _displaySettings = const PostSpinDisplaySettings();
  String _adminPin = '1234';
  bool _isAdminLoggedIn = false;
  bool? _adminSessionOverride;

  bool _isLoading = true;

  List<Player> get players => List.unmodifiable(_players);
  TournamentInfo get tournament => _tournament;
  List<AuctionTeam> get teams => List.unmodifiable(_teams);
  List<String> get unsoldPlayerIds => List.unmodifiable(_unsoldPlayerIds);
  List<String> get excludedPlayerIds => List.unmodifiable(_excludedPlayerIds);
  PostSpinDisplaySettings get displaySettings => _displaySettings;
  bool get isAdminLoggedIn => _adminSessionOverride ?? _isAdminLoggedIn;
  String get adminPin => _adminPin;
  bool get isLoading => _isLoading;

  Future<void>? _loadDataFuture;

  PlayerStorageService() {
    loadData();
  }

  Future<void> loadData() {
    _loadDataFuture ??= _internalLoadData().whenComplete(() {
      _loadDataFuture = null;
    });
    return _loadDataFuture!;
  }

  Future<void> _internalLoadData() async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Load Tournament Details
      final String? tournamentJson = prefs.getString(_tournamentKey);
      if (tournamentJson != null && tournamentJson.isNotEmpty) {
        try {
          _tournament = TournamentInfo.fromJson(tournamentJson);
        } catch (e) {
          debugPrint('Error parsing tournament info: $e');
          _tournament = TournamentInfo.defaultTournament();
        }
      } else {
        _tournament = TournamentInfo.defaultTournament();
        await _saveTournamentToPrefs();
      }

      // 2. Load Players
      final String? jsonString = prefs.getString(_storageKey);
      if (jsonString != null && jsonString.isNotEmpty) {
        final List<dynamic> decoded = json.decode(jsonString);
        _players = decoded.map((item) => Player.fromMap(item as Map<String, dynamic>)).toList();
      } else {
        _players = _getInitialSamplePlayers();
        await _savePlayersToPrefs();
      }

      // 3. Load Auction Teams
      final String? teamsJson = prefs.getString(_teamsKey);
      if (teamsJson != null && teamsJson.isNotEmpty) {
        try {
          final List<dynamic> decoded = json.decode(teamsJson);
          _teams = decoded.map((item) => AuctionTeam.fromMap(item as Map<String, dynamic>)).toList();
        } catch (e) {
          debugPrint('Error parsing teams: $e');
          _teams = AuctionTeam.defaultTeams();
        }
      } else {
        _teams = AuctionTeam.defaultTeams();
        await _saveTeamsToPrefs();
      }

      // 4. Load Unsold Player IDs
      final List<String>? unsoldList = prefs.getStringList(_unsoldKey);
      if (unsoldList != null) {
        _unsoldPlayerIds = List.from(unsoldList);
      } else {
        _unsoldPlayerIds = [];
      }

      // 5. Load Excluded from Auction Player IDs
      final List<String>? excludedList = prefs.getStringList(_excludedKey);
      if (excludedList != null) {
        _excludedPlayerIds = List.from(excludedList);
      } else {
        _excludedPlayerIds = [];
      }

      // 6. Load Post-Spin Display Settings
      final String? displayJson = prefs.getString(_displaySettingsKey);
      if (displayJson != null && displayJson.isNotEmpty) {
        _displaySettings = PostSpinDisplaySettings.fromJson(displayJson);
      } else {
        _displaySettings = const PostSpinDisplaySettings();
      }

      // 7. Load Admin PIN & Session
      _adminPin = prefs.getString(_adminPinKey) ?? '1234';
      _isAdminLoggedIn = prefs.getBool(_adminSessionKey) ?? false;
    } catch (e) {
      debugPrint('Error loading data: $e');
      _players = _getInitialSamplePlayers();
      _tournament = TournamentInfo.defaultTournament();
      _teams = AuctionTeam.defaultTeams();
      _unsoldPlayerIds = [];
      _excludedPlayerIds = [];
      _displaySettings = const PostSpinDisplaySettings();
      _adminPin = '1234';
      _isAdminLoggedIn = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // --- ADMIN SECURITY & AUTHENTICATION ---
  Future<bool> loginAdmin(String pin) async {
    if (pin.trim() == _adminPin.trim()) {
      _isAdminLoggedIn = true;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_adminSessionKey, true);
      } catch (e) {
        debugPrint('Error saving admin session: $e');
      }
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> logoutAdmin() async {
    _isAdminLoggedIn = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_adminSessionKey, false);
    } catch (e) {
      debugPrint('Error clearing admin session: $e');
    }
    notifyListeners();
  }

  Future<bool> changeAdminPin(String currentPin, String newPin) async {
    if (currentPin.trim() == _adminPin.trim() && newPin.trim().length >= 4) {
      _adminPin = newPin.trim();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_adminPinKey, _adminPin);
      } catch (e) {
        debugPrint('Error saving new admin pin: $e');
      }
      notifyListeners();
      return true;
    }
    return false;
  }

  void setAdminLoggedInForTesting(bool value) {
    _adminSessionOverride = value;
    _isAdminLoggedIn = value;
    notifyListeners();
  }

  // --- AUCTION POOL HELPERS ---
  bool isPlayerSold(String playerId) {
    for (var team in _teams) {
      if (team.boughtPlayers.any((b) => b.player.id == playerId)) {
        return true;
      }
    }
    return false;
  }

  bool isPlayerUnsold(String playerId) {
    return _unsoldPlayerIds.contains(playerId);
  }

  /// Automatically derives the remaining available players pool.
  /// Excludes players that are unselected/excluded from auction, sold, or marked unsold.
  /// Any newly registered player is instantly available in the wheel!
  List<Player> getAvailableAuctionPlayers({PlayingCategory? category}) {
    return _players.where((p) {
      if (isPlayerExcludedFromAuction(p.id)) return false;
      if (isPlayerSold(p.id)) return false;
      if (isPlayerUnsold(p.id)) return false;
      if (category != null && p.category != category) return false;
      return true;
    }).toList();
  }

  List<Player> getUnsoldPlayers() {
    return _players.where((p) => isPlayerUnsold(p.id)).toList();
  }

  AuctionTeam? getTeamForPlayer(String playerId) {
    for (var team in _teams) {
      if (team.boughtPlayers.any((b) => b.player.id == playerId)) {
        return team;
      }
    }
    return null;
  }

  BoughtPlayerInfo? getBoughtInfoForPlayer(String playerId) {
    for (var team in _teams) {
      for (var b in team.boughtPlayers) {
        if (b.player.id == playerId) return b;
      }
    }
    return null;
  }

  // --- AUCTION ACTIONS ---
  Future<bool> sellPlayerToTeam({
    required String teamId,
    required Player player,
    required double bidPrice,
  }) async {
    try {
      final teamIndex = _teams.indexWhere((t) => t.id == teamId);
      if (teamIndex != -1) {
        // Remove if previously marked unsold
        _unsoldPlayerIds.remove(player.id);

        final team = _teams[teamIndex];
        // Add to team's bought list
        final updatedBought = List<BoughtPlayerInfo>.from(team.boughtPlayers)
          ..add(BoughtPlayerInfo(player: player, bidAmount: bidPrice));

        _teams[teamIndex] = team.copyWith(boughtPlayers: updatedBought);

        await _saveTeamsToPrefs();
        await _saveUnsoldToPrefs();
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error selling player: $e');
      return false;
    }
  }

  /// Undo a player's sale: removes player from the buying team,
  /// restores the team's purse/balance, and returns player to the auction pool.
  Future<bool> undoPlayerSale(String playerId) async {
    try {
      bool found = false;
      for (int i = 0; i < _teams.length; i++) {
        final team = _teams[i];
        final boughtIndex = team.boughtPlayers.indexWhere((b) => b.player.id == playerId);
        if (boughtIndex != -1) {
          final updatedBought = List<BoughtPlayerInfo>.from(team.boughtPlayers)
            ..removeAt(boughtIndex);
          _teams[i] = team.copyWith(boughtPlayers: updatedBought);
          found = true;
          break;
        }
      }

      if (found) {
        await _saveTeamsToPrefs();
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error undoing player sale: $e');
      return false;
    }
  }

  /// Returns all sold players across all teams alongside their buying team and winning bid
  List<({Player player, AuctionTeam team, double bidAmount})> getAllSoldPlayersWithTeam() {
    final list = <({Player player, AuctionTeam team, double bidAmount})>[];
    for (var team in _teams) {
      for (var bought in team.boughtPlayers) {
        list.add((player: bought.player, team: team, bidAmount: bought.bidAmount));
      }
    }
    return list;
  }

  Future<void> markPlayerUnsold(String playerId) async {
    if (!_unsoldPlayerIds.contains(playerId)) {
      _unsoldPlayerIds.add(playerId);
      await _saveUnsoldToPrefs();
      notifyListeners();
    }
  }

  Future<void> reEnterPlayerToPool(String playerId) async {
    _unsoldPlayerIds.remove(playerId);
    await _saveUnsoldToPrefs();
    notifyListeners();
  }

  Future<void> reEnterAllUnsoldToPool() async {
    _unsoldPlayerIds.clear();
    await _saveUnsoldToPrefs();
    notifyListeners();
  }

  // --- AUCTION INCLUSION / EXCLUSION (SELECT / UNSELECT PLAYERS) ---
  bool isPlayerExcludedFromAuction(String playerId) {
    return _excludedPlayerIds.contains(playerId);
  }

  bool isPlayerIncludedInAuction(String playerId) {
    return !_excludedPlayerIds.contains(playerId);
  }

  Future<void> togglePlayerAuctionInclusion(String playerId) async {
    if (_excludedPlayerIds.contains(playerId)) {
      _excludedPlayerIds.remove(playerId);
    } else {
      _excludedPlayerIds.add(playerId);
    }
    await _saveExcludedToPrefs();
    notifyListeners();
  }

  Future<void> setPlayerAuctionInclusion(String playerId, bool included) async {
    if (included) {
      if (_excludedPlayerIds.remove(playerId)) {
        await _saveExcludedToPrefs();
        notifyListeners();
      }
    } else {
      if (!_excludedPlayerIds.contains(playerId)) {
        _excludedPlayerIds.add(playerId);
        await _saveExcludedToPrefs();
        notifyListeners();
      }
    }
  }

  Future<void> setAllPlayersAuctionInclusion(bool included) async {
    if (included) {
      _excludedPlayerIds.clear();
    } else {
      _excludedPlayerIds = _players.map((p) => p.id).toList();
    }
    await _saveExcludedToPrefs();
    notifyListeners();
  }

  List<Player> getExcludedAuctionPlayers() {
    return _players.where((p) => isPlayerExcludedFromAuction(p.id)).toList();
  }

  int get totalIncludedAuctionPlayersCount {
    return _players.where((p) => isPlayerIncludedInAuction(p.id)).length;
  }

  // --- POST-SPIN DISPLAY SETTINGS ---
  Future<void> updateDisplaySettings(PostSpinDisplaySettings settings) async {
    _displaySettings = settings;
    await _saveDisplaySettingsToPrefs();
    notifyListeners();
  }

  Future<void> _saveExcludedToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_excludedKey, _excludedPlayerIds);
    } catch (e) {
      debugPrint('Error saving excluded players: $e');
    }
  }

  Future<void> _saveDisplaySettingsToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_displaySettingsKey, _displaySettings.toJson());
    } catch (e) {
      debugPrint('Error saving display settings: $e');
    }
  }

  Future<void> addAuctionTeam({
    required String name,
    String? logoBase64,
    double totalPurse = 100000.0,
    int requiredPlayers = 11,
    double minBasePrice = 1000.0,
  }) async {
    final newTeam = AuctionTeam(
      id: 'team_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      logoBase64: logoBase64,
      totalPurse: totalPurse,
      requiredPlayers: requiredPlayers,
      minBasePrice: minBasePrice,
    );
    _teams.add(newTeam);
    await _saveTeamsToPrefs();
    notifyListeners();
  }

  Future<void> updateAuctionTeam(AuctionTeam updatedTeam) async {
    final idx = _teams.indexWhere((t) => t.id == updatedTeam.id);
    if (idx != -1) {
      _teams[idx] = updatedTeam;
      await _saveTeamsToPrefs();
      notifyListeners();
    }
  }

  Future<void> updateTeamPurseSettings({
    required String teamId,
    required String name,
    String? logoBase64,
    required double totalPurse,
    required int requiredPlayers,
    required double minBasePrice,
  }) async {
    final idx = _teams.indexWhere((t) => t.id == teamId);
    if (idx != -1) {
      _teams[idx] = _teams[idx].copyWith(
        name: name,
        logoBase64: logoBase64,
        totalPurse: totalPurse,
        requiredPlayers: requiredPlayers,
        minBasePrice: minBasePrice,
      );
      await _saveTeamsToPrefs();
      notifyListeners();
    }
  }

  Future<void> deleteAuctionTeam(String teamId) async {
    _teams.removeWhere((t) => t.id == teamId);
    await _saveTeamsToPrefs();
    notifyListeners();
  }

  Future<void> resetAuctionState() async {
    _unsoldPlayerIds.clear();
    _teams = _teams.map((t) => t.copyWith(boughtPlayers: [])).toList();
    await _saveTeamsToPrefs();
    await _saveUnsoldToPrefs();
    notifyListeners();
  }

  Future<void> _saveTeamsToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded = json.encode(_teams.map((t) => t.toMap()).toList());
      await prefs.setString(_teamsKey, encoded);
    } catch (e) {
      debugPrint('Error saving teams to prefs: $e');
    }
  }

  Future<void> _saveUnsoldToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_unsoldKey, _unsoldPlayerIds);
    } catch (e) {
      debugPrint('Error saving unsold to prefs: $e');
    }
  }

  // --- Tournament Management ---
  Future<bool> updateTournament(TournamentInfo info) async {
    try {
      _tournament = info;
      await _saveTournamentToPrefs();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error updating tournament: $e');
      return false;
    }
  }

  Future<void> _saveTournamentToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tournamentKey, _tournament.toJson());
    } catch (e) {
      debugPrint('Error saving tournament info: $e');
    }
  }

  // --- Player Management ---
  int getPlayerSlNo(Player player) {
    final chronological = List<Player>.from(_players);
    chronological.sort((a, b) => a.registeredAt.compareTo(b.registeredAt));
    final index = chronological.indexWhere((p) => p.id == player.id);
    return index != -1 ? index + 1 : 1;
  }

  Future<bool> addPlayer(Player player) async {
    try {
      _players.add(player);
      await _savePlayersToPrefs();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error adding player: $e');
      return false;
    }
  }

  Future<bool> updatePlayer(Player player) async {
    try {
      final index = _players.indexWhere((p) => p.id == player.id);
      if (index != -1) {
        _players[index] = player;
        await _savePlayersToPrefs();
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error updating player: $e');
      return false;
    }
  }

  Future<bool> deletePlayer(String id) async {
    try {
      _players.removeWhere((p) => p.id == id);
      _unsoldPlayerIds.remove(id);
      _excludedPlayerIds.remove(id);
      for (int i = 0; i < _teams.length; i++) {
        final filteredBought = _teams[i].boughtPlayers.where((b) => b.player.id != id).toList();
        _teams[i] = _teams[i].copyWith(boughtPlayers: filteredBought);
      }
      await _savePlayersToPrefs();
      await _saveTeamsToPrefs();
      await _saveUnsoldToPrefs();
      await _saveExcludedToPrefs();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error deleting player: $e');
      return false;
    }
  }

  Future<void> clearAllPlayers() async {
    _players.clear();
    _unsoldPlayerIds.clear();
    _excludedPlayerIds.clear();
    _teams = _teams.map((t) => t.copyWith(boughtPlayers: [])).toList();
    await _savePlayersToPrefs();
    await _saveTeamsToPrefs();
    await _saveUnsoldToPrefs();
    await _saveExcludedToPrefs();
    notifyListeners();
  }

  Future<void> resetToSampleData() async {
    _players = _getInitialSamplePlayers();
    _tournament = TournamentInfo.defaultTournament();
    _teams = AuctionTeam.defaultTeams();
    _unsoldPlayerIds.clear();
    await _savePlayersToPrefs();
    await _saveTournamentToPrefs();
    await _saveTeamsToPrefs();
    await _saveUnsoldToPrefs();
    notifyListeners();
  }

  Future<void> _savePlayersToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded = json.encode(_players.map((p) => p.toMap()).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (e) {
      debugPrint('Error saving players to SharedPreferences: $e');
    }
  }

  // --- GOOGLE DATABASE CLOUD SYNC ---
  Future<bool> pushToCloud() async {
    final payload = CloudAuctionPayload(
      tournament: _tournament,
      players: _players,
      teams: _teams,
      unsoldPlayerIds: _unsoldPlayerIds,
      excludedPlayerIds: _excludedPlayerIds,
    );
    return await cloudService.pushAuctionData(payload);
  }

  Future<bool> pullFromCloud({String? customUrl, String? customRoom}) async {
    final payload = await cloudService.pullAuctionData(customUrl: customUrl, customRoom: customRoom);
    if (payload != null) {
      _tournament = payload.tournament;
      _players = payload.players;
      _teams = payload.teams;
      _unsoldPlayerIds = payload.unsoldPlayerIds;
      _excludedPlayerIds = payload.excludedPlayerIds;

      await _saveTournamentToPrefs();
      await _savePlayersToPrefs();
      await _saveTeamsToPrefs();
      await _saveUnsoldToPrefs();
      await _saveExcludedToPrefs();
      notifyListeners();
      return true;
    }
    return false;
  }

  void _triggerAutoSyncIfEnabled() {
    if (cloudService.config.isConfigured && cloudService.config.autoSyncEnabled) {
      pushToCloud().catchError((e) {
        debugPrint('AutoSync error: $e');
        return false;
      });
    }
  }

  // Statistics helpers
  Map<JerseySize, int> getJerseySizeBreakdown() {
    final Map<JerseySize, int> counts = {
      for (var size in JerseySize.values) size: 0,
    };
    for (var player in _players) {
      counts[player.jerseySize] = (counts[player.jerseySize] ?? 0) + 1;
    }
    return counts;
  }

  Map<PlayingCategory, int> getCategoryBreakdown() {
    final Map<PlayingCategory, int> counts = {
      for (var cat in PlayingCategory.values) cat: 0,
    };
    for (var player in _players) {
      counts[player.category] = (counts[player.category] ?? 0) + 1;
    }
    return counts;
  }

  static List<Player> _getInitialSamplePlayers() {
    final baseTime = DateTime.now().subtract(const Duration(days: 3));
    return [
      Player(
        id: 'sample-1',
        name: 'Sanju Samson',
        place: 'Trivandrum',
        phoneNumber: '9847123456',
        club: 'Kerala Cricket Association',
        category: PlayingCategory.wk,
        jerseySize: JerseySize.large,
        jerseyNumber: '9',
        battingStyle: 'Right-hand bat',
        bowlingStyle: 'Right-arm off break',
        registeredAt: baseTime,
      ),
      Player(
        id: 'sample-2',
        name: 'Rohan Kunnummal',
        place: 'Kozhikode',
        phoneNumber: '9744234567',
        club: 'Calicut CC',
        category: PlayingCategory.batter,
        jerseySize: JerseySize.medium,
        jerseyNumber: '17',
        battingStyle: 'Right-hand bat',
        bowlingStyle: 'Right-arm medium',
        registeredAt: baseTime.add(const Duration(hours: 4)),
      ),
      Player(
        id: 'sample-3',
        name: 'Basil Thampi',
        place: 'Perumbavoor, Ernakulam',
        phoneNumber: '9446345678',
        club: 'Ernakulam Strikers',
        category: PlayingCategory.bowler,
        jerseySize: JerseySize.xl,
        jerseyNumber: '13',
        battingStyle: 'Right-hand bat',
        bowlingStyle: 'Right-arm fast-medium',
        registeredAt: baseTime.add(const Duration(hours: 12)),
      ),
      Player(
        id: 'sample-4',
        name: 'Sachin Baby',
        place: 'Thodupuzha',
        phoneNumber: '9895456789',
        club: 'Highland Royals',
        category: PlayingCategory.allrounder,
        jerseySize: JerseySize.large,
        jerseyNumber: '7',
        battingStyle: 'Left-hand bat',
        bowlingStyle: 'Right-arm off break',
        registeredAt: baseTime.add(const Duration(hours: 20)),
      ),
    ];
  }
}
