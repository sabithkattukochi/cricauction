import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/auction_display_settings.dart';
import '../models/player_model.dart';
import '../models/team_auction_model.dart';
import '../models/tournament_model.dart';
import 'cloud_database_service.dart';

class PlayerStorageService extends ChangeNotifier {
  // Multi-tournament master keys
  static const String _tournamentsListKey = 'cricket_tournaments_list_v2';
  static const String _activeTournamentIdKey = 'cricket_active_tournament_id_v2';

  // Admin authentication keys
  static const String _adminPinKey = 'cricket_admin_pin_v1';
  static const String _adminSessionKey = 'cricket_admin_session_v1';

  // Legacy keys for fallback & auto-migration
  static const String _legacyStorageKey = 'cricket_registered_players_v1';
  static const String _legacyTournamentKey = 'cricket_tournament_info_v1';
  static const String _legacyTeamsKey = 'cricket_auction_teams_v1';
  static const String _legacyUnsoldKey = 'cricket_auction_unsold_v1';
  static const String _legacyExcludedKey = 'cricket_auction_excluded_v1';
  static const String _legacyDisplaySettingsKey = 'cricket_auction_display_settings_v1';

  // Helper key generators for per-tournament scoped storage
  String _playersKeyFor(String id) => 'cricket_t_${id}_players_v2';
  String _teamsKeyFor(String id) => 'cricket_t_${id}_teams_v2';
  String _unsoldKeyFor(String id) => 'cricket_t_${id}_unsold_v2';
  String _excludedKeyFor(String id) => 'cricket_t_${id}_excluded_v2';
  String _displaySettingsKeyFor(String id) => 'cricket_t_${id}_display_settings_v2';

  final CloudDatabaseService cloudService = CloudDatabaseService();

  // Multi-tournament state
  List<TournamentInfo> _tournaments = [];
  String _activeTournamentId = 'default_tournament';

  // Active tournament scoped state
  List<Player> _players = [];
  List<AuctionTeam> _teams = AuctionTeam.defaultTeams();
  List<String> _unsoldPlayerIds = [];
  List<String> _excludedPlayerIds = [];
  PostSpinDisplaySettings _displaySettings = const PostSpinDisplaySettings();

  // Global admin security state
  String _adminPin = '1234';
  bool _isAdminLoggedIn = false;
  bool? _adminSessionOverride;

  bool _isLoading = true;

  // Getters
  List<Player> get players => List.unmodifiable(_players);
  TournamentInfo get tournament {
    final idx = _tournaments.indexWhere((t) => t.id == _activeTournamentId);
    if (idx != -1) return _tournaments[idx];
    if (_tournaments.isNotEmpty) return _tournaments.first;
    return TournamentInfo.defaultTournament();
  }
  List<TournamentInfo> get allTournaments => List.unmodifiable(_tournaments);
  String get activeTournamentId => _activeTournamentId;
  List<AuctionTeam> get teams => List.unmodifiable(_teams);
  List<String> get unsoldPlayerIds => List.unmodifiable(_unsoldPlayerIds);
  List<String> get excludedPlayerIds => List.unmodifiable(_excludedPlayerIds);
  PostSpinDisplaySettings get displaySettings => _displaySettings;
  bool get isAdminLoggedIn => _adminSessionOverride ?? _isAdminLoggedIn;
  String get adminPin => _adminPin;
  bool get isLoading => _isLoading;

  Future<void>? _loadDataFuture;

  PlayerStorageService({String? initialTournamentIdFromUrl}) {
    loadData(initialTournamentIdFromUrl: initialTournamentIdFromUrl);
  }

  Future<void> loadData({String? initialTournamentIdFromUrl}) {
    _loadDataFuture ??= _internalLoadData(initialTournamentIdFromUrl: initialTournamentIdFromUrl).whenComplete(() {
      _loadDataFuture = null;
    });
    return _loadDataFuture!;
  }

  Future<void> _internalLoadData({String? initialTournamentIdFromUrl}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Load Admin credentials
      _adminPin = prefs.getString(_adminPinKey) ?? '1234';
      _isAdminLoggedIn = prefs.getBool(_adminSessionKey) ?? false;

      // 2. Load Master Tournaments List
      final String? tournamentsJson = prefs.getString(_tournamentsListKey);
      if (tournamentsJson != null && tournamentsJson.isNotEmpty) {
        try {
          final List<dynamic> decoded = json.decode(tournamentsJson);
          _tournaments = decoded.map((m) => TournamentInfo.fromMap(m as Map<String, dynamic>)).toList();
        } catch (e) {
          debugPrint('Error decoding tournaments list: $e');
          _tournaments = [];
        }
      }

      // If no tournaments list exists, seamlessly migrate from legacy single tournament storage
      if (_tournaments.isEmpty) {
        TournamentInfo defaultTourn;
        final String? legacyTournJson = prefs.getString(_legacyTournamentKey);
        if (legacyTournJson != null && legacyTournJson.isNotEmpty) {
          try {
            defaultTourn = TournamentInfo.fromJson(legacyTournJson);
          } catch (_) {
            defaultTourn = TournamentInfo.defaultTournament();
          }
        } else {
          defaultTourn = TournamentInfo.defaultTournament();
        }

        _tournaments = [defaultTourn];
        _activeTournamentId = defaultTourn.id;
        await _saveTournamentsListToPrefs();

        // Migrate legacy players into default tournament key
        final String? legacyPlayers = prefs.getString(_legacyStorageKey);
        if (legacyPlayers != null && legacyPlayers.isNotEmpty) {
          await prefs.setString(_playersKeyFor(_activeTournamentId), legacyPlayers);
        }

        // Migrate legacy teams into default tournament key
        final String? legacyTeams = prefs.getString(_legacyTeamsKey);
        if (legacyTeams != null && legacyTeams.isNotEmpty) {
          await prefs.setString(_teamsKeyFor(_activeTournamentId), legacyTeams);
        }

        // Migrate legacy unsold list
        final List<String>? legacyUnsold = prefs.getStringList(_legacyUnsoldKey);
        if (legacyUnsold != null) {
          await prefs.setStringList(_unsoldKeyFor(_activeTournamentId), legacyUnsold);
        }

        // Migrate legacy excluded list
        final List<String>? legacyExcluded = prefs.getStringList(_legacyExcludedKey);
        if (legacyExcluded != null) {
          await prefs.setStringList(_excludedKeyFor(_activeTournamentId), legacyExcluded);
        }

        // Migrate legacy display settings
        final String? legacyDisplay = prefs.getString(_legacyDisplaySettingsKey);
        if (legacyDisplay != null) {
          await prefs.setString(_displaySettingsKeyFor(_activeTournamentId), legacyDisplay);
        }
      }

      // Determine active tournament ID:
      // Priority 1: Direct tournament ID from shared URL link
      final urlTId = (initialTournamentIdFromUrl != null && initialTournamentIdFromUrl.trim().isNotEmpty)
          ? initialTournamentIdFromUrl.trim()
          : null;

      if (urlTId != null) {
        if (_tournaments.any((t) => t.id == urlTId)) {
          _activeTournamentId = urlTId;
        } else {
          // New tournament link opened on a fresh device!
          final provisional = TournamentInfo(
            id: urlTId,
            name: 'Tournament $urlTId',
            venue: 'Tournament Arena',
            startDate: DateTime.now(),
            endDate: DateTime.now().add(const Duration(days: 3)),
          );
          _tournaments.add(provisional);
          _activeTournamentId = urlTId;
          await _saveTournamentsListToPrefs();
        }
      } else {
        // Priority 2: Stored active tournament from local preferences
        final storedActiveId = prefs.getString(_activeTournamentIdKey);
        if (storedActiveId != null && _tournaments.any((t) => t.id == storedActiveId)) {
          _activeTournamentId = storedActiveId;
        } else {
          _activeTournamentId = _tournaments.first.id;
        }
      }

      // 3. Load active tournament's data
      await _loadActiveTournamentData(prefs);

      // 4. If cloud database is configured or local server is active, pull latest database snapshot
      if (cloudService.isConfigured) {
        await pullFromCloud();
      }
    } catch (e) {
      debugPrint('Error loading data: $e');
      _tournaments = [TournamentInfo.defaultTournament()];
      _activeTournamentId = _tournaments.first.id;
      _players = _getInitialSamplePlayers();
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

  Future<void> _loadActiveTournamentData(SharedPreferences prefs) async {
    // 1. Load Players for active tournament
    final String? playersJson = prefs.getString(_playersKeyFor(_activeTournamentId));
    if (playersJson != null && playersJson.isNotEmpty) {
      try {
        final List<dynamic> decoded = json.decode(playersJson);
        _players = decoded.map((item) => Player.fromMap(item as Map<String, dynamic>)).toList();
      } catch (e) {
        debugPrint('Error decoding players for $_activeTournamentId: $e');
        _players = [];
      }
    } else {
      // If default tournament has no players, initialize with sample players
      if (_activeTournamentId == 'default_tournament') {
        _players = _getInitialSamplePlayers();
        await _savePlayersToPrefs();
      } else {
        _players = [];
      }
    }

    // 2. Load Teams for active tournament
    final String? teamsJson = prefs.getString(_teamsKeyFor(_activeTournamentId));
    if (teamsJson != null && teamsJson.isNotEmpty) {
      try {
        final List<dynamic> decoded = json.decode(teamsJson);
        _teams = decoded.map((item) => AuctionTeam.fromMap(item as Map<String, dynamic>)).toList();
      } catch (e) {
        debugPrint('Error decoding teams for $_activeTournamentId: $e');
        _teams = AuctionTeam.defaultTeams();
      }
    } else {
      _teams = AuctionTeam.defaultTeams();
      await _saveTeamsToPrefs();
    }

    // 3. Load Unsold players
    final List<String>? unsold = prefs.getStringList(_unsoldKeyFor(_activeTournamentId));
    _unsoldPlayerIds = unsold != null ? List.from(unsold) : [];

    // 4. Load Excluded players
    final List<String>? excluded = prefs.getStringList(_excludedKeyFor(_activeTournamentId));
    _excludedPlayerIds = excluded != null ? List.from(excluded) : [];

    // 5. Load Display Settings
    final String? displayJson = prefs.getString(_displaySettingsKeyFor(_activeTournamentId));
    if (displayJson != null && displayJson.isNotEmpty) {
      try {
        _displaySettings = PostSpinDisplaySettings.fromJson(displayJson);
      } catch (_) {
        _displaySettings = const PostSpinDisplaySettings();
      }
    } else {
      _displaySettings = const PostSpinDisplaySettings();
    }
  }

  // --- MULTI-TOURNAMENT MANAGEMENT ---

  /// Switches active tournament, saving current tournament data and loading target tournament data.
  Future<void> switchTournament(String tournamentId) async {
    await loadData();
    if (_activeTournamentId == tournamentId && _tournaments.any((t) => t.id == tournamentId)) return;

    final targetExists = _tournaments.any((t) => t.id == tournamentId);
    if (!targetExists) {
      final provisional = TournamentInfo(
        id: tournamentId,
        name: 'Tournament $tournamentId',
        venue: 'Tournament Arena',
        startDate: DateTime.now(),
        endDate: DateTime.now().add(const Duration(days: 3)),
      );
      _tournaments.add(provisional);
      await _saveTournamentsListToPrefs();
    }

    // 1. Save current tournament's data
    await _saveCurrentTournamentData();

    // 2. Switch active ID
    _activeTournamentId = tournamentId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeTournamentIdKey, tournamentId);

    // 3. Load target tournament's data
    await _loadActiveTournamentData(prefs);

    notifyListeners();

    // 4. If cloud sync is enabled, automatically pull latest data for this tournament
    if (cloudService.config.isConfigured) {
      pullFromCloud(targetTournamentId: tournamentId);
    }
  }

  /// Creates a new tournament with its own isolated roster, teams, and auction state.
  Future<TournamentInfo> createTournament({
    required String name,
    required String venue,
    required DateTime startDate,
    required DateTime endDate,
    String? organizer,
    String? contactPhone,
    String? logoBase64,
    double registrationFee = 0.0,
    bool isOpenForRegistration = true,
    String? rules,
    String? titleSponsor,
    String? titleSponsorLogo,
    List<TournamentSponsor>? sponsors,
    bool autoSwitch = true,
  }) async {
    final id = 't_${DateTime.now().millisecondsSinceEpoch}';
    final newTourn = TournamentInfo(
      id: id,
      name: name,
      venue: venue,
      startDate: startDate,
      endDate: endDate,
      organizer: organizer,
      contactPhone: contactPhone,
      logoBase64: logoBase64,
      registrationFee: registrationFee,
      isOpenForRegistration: isOpenForRegistration,
      rules: rules,
      titleSponsor: titleSponsor,
      titleSponsorLogo: titleSponsorLogo,
      sponsors: sponsors,
    );

    _tournaments.add(newTourn);
    await _saveTournamentsListToPrefs();

    // Initialize isolated storage for new tournament
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_playersKeyFor(id), json.encode([]));
    await prefs.setString(_teamsKeyFor(id), json.encode(AuctionTeam.defaultTeams().map((t) => t.toMap()).toList()));
    await prefs.setStringList(_unsoldKeyFor(id), []);
    await prefs.setStringList(_excludedKeyFor(id), []);
    await prefs.setString(_displaySettingsKeyFor(id), const PostSpinDisplaySettings().toJson());

    if (autoSwitch) {
      await switchTournament(id);
    } else {
      notifyListeners();
    }
    return newTourn;
  }

  /// Updates tournament metadata (name, venue, dates, fee, rules, logo, open/closed status).
  Future<bool> updateTournament(TournamentInfo info) async {
    try {
      final idx = _tournaments.indexWhere((t) => t.id == info.id);
      if (idx != -1) {
        _tournaments[idx] = info;
      } else {
        _tournaments.add(info);
      }
      await _saveTournamentsListToPrefs();
      notifyListeners();
      _triggerAutoSyncIfEnabled();
      return true;
    } catch (e) {
      debugPrint('Error updating tournament: $e');
      return false;
    }
  }

  /// Deletes a tournament and cleans up all its data.
  Future<bool> deleteTournament(String tournamentId) async {
    if (_tournaments.length <= 1) {
      return false; // Cannot delete only tournament
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_playersKeyFor(tournamentId));
      await prefs.remove(_teamsKeyFor(tournamentId));
      await prefs.remove(_unsoldKeyFor(tournamentId));
      await prefs.remove(_excludedKeyFor(tournamentId));
      await prefs.remove(_displaySettingsKeyFor(tournamentId));

      _tournaments.removeWhere((t) => t.id == tournamentId);
      await _saveTournamentsListToPrefs();

      if (_activeTournamentId == tournamentId) {
        final nextId = _tournaments.first.id;
        await switchTournament(nextId);
      } else {
        notifyListeners();
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting tournament: $e');
      return false;
    }
  }

  /// Returns a clean cloud room ID scoped to the given tournament
  String getCloudRoomForTournament(String tournamentId) {
    return cloudService.getRoomIdForTournament(tournamentId);
  }

  /// Generates a shareable URL directly linking to this tournament's registration form.
  String getShareableRegistrationUrl([String? tournamentId]) {
    final tId = tournamentId ?? _activeTournamentId;
    String base = 'http://localhost:8080';
    if (kIsWeb) {
      try {
        base = Uri.base.origin;
      } catch (_) {}
    }
    var url = '$base/?tournament=$tId';
    if (cloudService.config.isConfigured) {
      final dbEnc = Uri.encodeComponent(cloudService.config.databaseUrl);
      final roomEnc = Uri.encodeComponent(getCloudRoomForTournament(tId));
      url += '&db=$dbEnc&room=$roomEnc';
    }
    return url;
  }

  /// Generates a shareable URL directly linking to this tournament's spectator live stream.
  String getShareableSpectatorUrl([String? tournamentId]) {
    final tId = tournamentId ?? _activeTournamentId;
    String base = 'http://localhost:8080';
    if (kIsWeb) {
      try {
        base = Uri.base.origin;
      } catch (_) {}
    }
    var url = '$base/?tournament=$tId&mode=spectator';
    if (cloudService.config.isConfigured) {
      final dbEnc = Uri.encodeComponent(cloudService.config.databaseUrl);
      final roomEnc = Uri.encodeComponent(getCloudRoomForTournament(tId));
      url += '&db=$dbEnc&room=$roomEnc';
    }
    return url;
  }

  // --- SAVE HELPERS ---
  Future<void> _saveTournamentsListToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded = json.encode(_tournaments.map((t) => t.toMap()).toList());
      await prefs.setString(_tournamentsListKey, encoded);
      // Also update legacy single-tournament key with active tournament for backwards safety
      await prefs.setString(_legacyTournamentKey, tournament.toJson());
    } catch (e) {
      debugPrint('Error saving tournaments list: $e');
    }
  }

  Future<void> _saveCurrentTournamentData() async {
    await _savePlayersToPrefs();
    await _saveTeamsToPrefs();
    await _saveUnsoldToPrefs();
    await _saveExcludedToPrefs();
    await _saveDisplaySettingsToPrefs();
  }

  Future<void> _savePlayersToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded = json.encode(_players.map((p) => p.toMap()).toList());
      await prefs.setString(_playersKeyFor(_activeTournamentId), encoded);
      // Legacy key mirror for backwards compatibility if default tournament
      if (_activeTournamentId == 'default_tournament') {
        await prefs.setString(_legacyStorageKey, encoded);
      }
    } catch (e) {
      debugPrint('Error saving players: $e');
    }
  }

  Future<void> _saveTeamsToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded = json.encode(_teams.map((t) => t.toMap()).toList());
      await prefs.setString(_teamsKeyFor(_activeTournamentId), encoded);
      if (_activeTournamentId == 'default_tournament') {
        await prefs.setString(_legacyTeamsKey, encoded);
      }
      _triggerAutoSyncIfEnabled();
    } catch (e) {
      debugPrint('Error saving teams: $e');
    }
  }

  Future<void> _saveUnsoldToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_unsoldKeyFor(_activeTournamentId), _unsoldPlayerIds);
      if (_activeTournamentId == 'default_tournament') {
        await prefs.setStringList(_legacyUnsoldKey, _unsoldPlayerIds);
      }
      _triggerAutoSyncIfEnabled();
    } catch (e) {
      debugPrint('Error saving unsold players: $e');
    }
  }

  Future<void> _saveExcludedToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_excludedKeyFor(_activeTournamentId), _excludedPlayerIds);
      if (_activeTournamentId == 'default_tournament') {
        await prefs.setStringList(_legacyExcludedKey, _excludedPlayerIds);
      }
    } catch (e) {
      debugPrint('Error saving excluded players: $e');
    }
  }

  Future<void> _saveDisplaySettingsToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_displaySettingsKeyFor(_activeTournamentId), _displaySettings.toJson());
      if (_activeTournamentId == 'default_tournament') {
        await prefs.setString(_legacyDisplaySettingsKey, _displaySettings.toJson());
      }
    } catch (e) {
      debugPrint('Error saving display settings: $e');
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
        _unsoldPlayerIds.remove(player.id);

        final team = _teams[teamIndex];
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

  bool isPlayerBought(String playerId) {
    return _teams.any((t) => t.boughtPlayers.any((b) => b.player.id == playerId));
  }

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

  /// Directly drafts a player into a team without auction procedure.
  Future<bool> directDraftPlayer({
    required String teamId,
    required Player player,
    required double draftAmount,
    String? squadRole,
  }) async {
    try {
      final teamIndex = _teams.indexWhere((t) => t.id == teamId);
      if (teamIndex == -1) return false;

      // Remove from any other team if already bought
      await undoPlayerSale(player.id);
      _unsoldPlayerIds.remove(player.id);

      final team = _teams[teamIndex];

      // Enforce unique captain and vice-captain per team
      final updatedBought = team.boughtPlayers.map((b) {
        if (squadRole == 'captain' && b.squadRole == 'captain') {
          return b.copyWith(clearRole: true);
        }
        if (squadRole == 'vice_captain' && b.squadRole == 'vice_captain') {
          return b.copyWith(clearRole: true);
        }
        return b;
      }).toList();

      updatedBought.add(
        BoughtPlayerInfo(
          player: player,
          bidAmount: draftAmount,
          squadRole: squadRole,
          isDirectDraft: true,
        ),
      );

      _teams[teamIndex] = team.copyWith(boughtPlayers: updatedBought);
      await _saveTeamsToPrefs();
      await _saveUnsoldToPrefs();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error direct drafting player: $e');
      return false;
    }
  }

  /// Sets the squad role for a player in a team ('captain', 'vice_captain', 'icon', or null).
  Future<bool> setPlayerSquadRole(String teamId, String playerId, String? squadRole) async {
    try {
      final teamIndex = _teams.indexWhere((t) => t.id == teamId);
      if (teamIndex == -1) return false;

      final team = _teams[teamIndex];
      final updatedBought = team.boughtPlayers.map((b) {
        if (b.player.id == playerId) {
          return b.copyWith(squadRole: squadRole, clearRole: squadRole == null);
        }
        // Unique captain / vice-captain enforcement
        if (squadRole == 'captain' && b.squadRole == 'captain') {
          return b.copyWith(clearRole: true);
        }
        if (squadRole == 'vice_captain' && b.squadRole == 'vice_captain') {
          return b.copyWith(clearRole: true);
        }
        return b;
      }).toList();

      _teams[teamIndex] = team.copyWith(boughtPlayers: updatedBought);
      await _saveTeamsToPrefs();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error setting squad role: $e');
      return false;
    }
  }

  /// Releases a player from a team back to the available pool.
  Future<bool> releasePlayerFromTeam(String teamId, String playerId) async {
    return undoPlayerSale(playerId);
  }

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

  // --- AUCTION INCLUSION / EXCLUSION ---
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

  // --- TEAM MANAGEMENT ---
  Future<void> addAuctionTeam({
    required String name,
    String? logoBase64,
    String? ownerName,
    String? iconPlayer,
    String? shortCode,
    String? colorHex,
    double totalPurse = 100000.0,
    int requiredPlayers = 11,
    double minBasePrice = 1000.0,
  }) async {
    final newTeam = AuctionTeam(
      id: 'team_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      logoBase64: logoBase64,
      ownerName: ownerName,
      iconPlayer: iconPlayer,
      shortCode: shortCode,
      colorHex: colorHex,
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
    String? ownerName,
    String? iconPlayer,
    String? shortCode,
    String? colorHex,
    required double totalPurse,
    required int requiredPlayers,
    required double minBasePrice,
  }) async {
    final idx = _teams.indexWhere((t) => t.id == teamId);
    if (idx != -1) {
      _teams[idx] = _teams[idx].copyWith(
        name: name,
        logoBase64: logoBase64,
        ownerName: ownerName,
        iconPlayer: iconPlayer,
        shortCode: shortCode,
        colorHex: colorHex,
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

  // --- PLAYER MANAGEMENT ---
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
      if (cloudService.config.isConfigured) {
        cloudService.registerPlayerOnline(
          player,
          customRoom: getCloudRoomForTournament(_activeTournamentId),
        );
        _triggerAutoSyncIfEnabled();
      }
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
        if (cloudService.config.isConfigured) {
          cloudService.registerPlayerOnline(
            player,
            customRoom: getCloudRoomForTournament(_activeTournamentId),
          );
          _triggerAutoSyncIfEnabled();
        }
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
    _teams = AuctionTeam.defaultTeams();
    _unsoldPlayerIds.clear();
    await _savePlayersToPrefs();
    await _saveTeamsToPrefs();
    await _saveUnsoldToPrefs();
    notifyListeners();
  }

  // --- GOOGLE DATABASE CLOUD SYNC ---
  Future<bool> pushToCloud([String? targetTournamentId]) async {
    final tId = targetTournamentId ?? _activeTournamentId;
    final targetTourn = _tournaments.firstWhere((t) => t.id == tId, orElse: () => tournament);
    final payload = CloudAuctionPayload(
      tournament: targetTourn,
      players: _players,
      teams: _teams,
      unsoldPlayerIds: _unsoldPlayerIds,
      excludedPlayerIds: _excludedPlayerIds,
    );
    final room = getCloudRoomForTournament(tId);
    return await cloudService.pushAuctionData(payload, customRoom: room);
  }

  Future<bool> pullFromCloud({String? customUrl, String? customRoom, String? targetTournamentId}) async {
    final tId = targetTournamentId ?? _activeTournamentId;
    final room = customRoom ?? getCloudRoomForTournament(tId);
    final payload = await cloudService.pullAuctionData(customUrl: customUrl, customRoom: room);
    if (payload != null) {
      // 1. Update/Add tournament in master list
      final idx = _tournaments.indexWhere((t) => t.id == payload.tournament.id);
      if (idx != -1) {
        _tournaments[idx] = payload.tournament;
      } else {
        _tournaments.add(payload.tournament);
      }
      await _saveTournamentsListToPrefs();

      // 2. Synchronize data into storage
      if (_activeTournamentId == payload.tournament.id) {
        // Merge online players so new registrations are absorbed safely
        final existingMap = {for (var p in _players) p.id: p};
        for (final cp in payload.players) {
          existingMap[cp.id] = cp;
        }
        _players = existingMap.values.toList();
        await _savePlayersToPrefs();

        _teams = payload.teams;
        _unsoldPlayerIds = payload.unsoldPlayerIds;
        _excludedPlayerIds = payload.excludedPlayerIds;
        await _saveCurrentTournamentData();
      } else {
        // Save to target tournament's isolated keys without touching active tournament
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_playersKeyFor(payload.tournament.id), json.encode(payload.players.map((p) => p.toMap()).toList()));
        await prefs.setString(_teamsKeyFor(payload.tournament.id), json.encode(payload.teams.map((t) => t.toMap()).toList()));
        await prefs.setStringList(_unsoldKeyFor(payload.tournament.id), payload.unsoldPlayerIds);
        await prefs.setStringList(_excludedKeyFor(payload.tournament.id), payload.excludedPlayerIds);
      }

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
