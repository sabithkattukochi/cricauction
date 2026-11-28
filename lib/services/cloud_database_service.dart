import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/player_model.dart';
import '../models/team_auction_model.dart';
import '../models/tournament_model.dart';

class CloudSyncConfig {
  final String databaseUrl;
  final String tournamentRoomId;
  final String? authToken;
  final bool autoSyncEnabled;
  final DateTime? lastSyncedAt;

  const CloudSyncConfig({
    this.databaseUrl = '',
    this.tournamentRoomId = 'cricket_auction_live',
    this.authToken,
    this.autoSyncEnabled = true,
    this.lastSyncedAt,
  });

  bool get isConfigured {
    if (databaseUrl.trim().isNotEmpty && tournamentRoomId.trim().isNotEmpty) return true;
    if (kIsWeb) {
      try {
        final origin = Uri.base.origin;
        if (origin.contains('localhost') || origin.contains('127.0.0.1')) return true;
      } catch (_) {}
    }
    return false;
  }

  CloudSyncConfig copyWith({
    String? databaseUrl,
    String? tournamentRoomId,
    String? authToken,
    bool? autoSyncEnabled,
    DateTime? lastSyncedAt,
  }) {
    return CloudSyncConfig(
      databaseUrl: databaseUrl ?? this.databaseUrl,
      tournamentRoomId: tournamentRoomId ?? this.tournamentRoomId,
      authToken: authToken ?? this.authToken,
      autoSyncEnabled: autoSyncEnabled ?? this.autoSyncEnabled,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'databaseUrl': databaseUrl,
      'tournamentRoomId': tournamentRoomId,
      'authToken': authToken,
      'autoSyncEnabled': autoSyncEnabled,
      'lastSyncedAt': lastSyncedAt?.toIso8601String(),
    };
  }

  factory CloudSyncConfig.fromMap(Map<String, dynamic> map) {
    return CloudSyncConfig(
      databaseUrl: map['databaseUrl'] ?? '',
      tournamentRoomId: map['tournamentRoomId'] ?? 'cricket_auction_live',
      authToken: map['authToken'],
      autoSyncEnabled: map['autoSyncEnabled'] ?? false,
      lastSyncedAt: map['lastSyncedAt'] != null ? DateTime.tryParse(map['lastSyncedAt']) : null,
    );
  }
}

class CloudAuctionPayload {
  final TournamentInfo tournament;
  final List<Player> players;
  final List<AuctionTeam> teams;
  final List<String> unsoldPlayerIds;
  final List<String> excludedPlayerIds;
  final DateTime updatedAt;

  CloudAuctionPayload({
    required this.tournament,
    required this.players,
    required this.teams,
    required this.unsoldPlayerIds,
    required this.excludedPlayerIds,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'tournament': tournament.toMap(),
      'players': players.map((p) => p.toMap()).toList(),
      'teams': teams.map((t) => t.toMap()).toList(),
      'unsoldPlayerIds': unsoldPlayerIds,
      'excludedPlayerIds': excludedPlayerIds,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory CloudAuctionPayload.fromMap(Map<String, dynamic> map) {
    List<Player> parsedPlayers = [];
    if (map['players'] != null) {
      if (map['players'] is List) {
        parsedPlayers = (map['players'] as List)
            .whereType<Map>()
            .map((p) => Player.fromMap(Map<String, dynamic>.from(p)))
            .toList();
      } else if (map['players'] is Map) {
        parsedPlayers = (map['players'] as Map)
            .values
            .whereType<Map>()
            .map((p) => Player.fromMap(Map<String, dynamic>.from(p)))
            .toList();
      }
    }

    List<AuctionTeam> parsedTeams = AuctionTeam.defaultTeams();
    if (map['teams'] != null) {
      if (map['teams'] is List) {
        parsedTeams = (map['teams'] as List)
            .whereType<Map>()
            .map((t) => AuctionTeam.fromMap(Map<String, dynamic>.from(t)))
            .toList();
      } else if (map['teams'] is Map) {
        parsedTeams = (map['teams'] as Map)
            .values
            .whereType<Map>()
            .map((t) => AuctionTeam.fromMap(Map<String, dynamic>.from(t)))
            .toList();
      }
    }

    return CloudAuctionPayload(
      tournament: map['tournament'] != null
          ? TournamentInfo.fromMap(Map<String, dynamic>.from(map['tournament']))
          : TournamentInfo.defaultTournament(),
      players: parsedPlayers,
      teams: parsedTeams,
      unsoldPlayerIds: map['unsoldPlayerIds'] != null ? List<String>.from(map['unsoldPlayerIds']) : [],
      excludedPlayerIds: map['excludedPlayerIds'] != null ? List<String>.from(map['excludedPlayerIds']) : [],
      updatedAt: map['updatedAt'] != null ? DateTime.tryParse(map['updatedAt']) ?? DateTime.now() : DateTime.now(),
    );
  }
}

class CloudDatabaseService extends ChangeNotifier {
  static const String _configKey = 'cricket_cloud_sync_config_v1';

  CloudSyncConfig _config = const CloudSyncConfig();
  bool _isSyncing = false;
  String? _lastError;

  CloudSyncConfig get config => _config;
  bool get isSyncing => _isSyncing;
  String? get lastError => _lastError;
  String get effectiveDatabaseUrl {
    if (_config.databaseUrl.trim().isNotEmpty) {
      return _config.databaseUrl.trim();
    }
    if (kIsWeb) {
      try {
        final origin = Uri.base.origin;
        if (origin.contains('localhost') || origin.contains('127.0.0.1')) {
          return origin;
        }
      } catch (_) {}
    }
    return '';
  }

  bool get isConfigured => effectiveDatabaseUrl.isNotEmpty && _config.tournamentRoomId.trim().isNotEmpty;

  CloudDatabaseService() {
    loadConfig();
  }

  Future<void> loadConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_configKey);
      if (jsonString != null && jsonString.isNotEmpty) {
        _config = CloudSyncConfig.fromMap(json.decode(jsonString));
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading cloud sync config: $e');
    }
  }

  Future<void> saveConfig(CloudSyncConfig newConfig) async {
    _config = newConfig;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_configKey, json.encode(_config.toMap()));
    } catch (e) {
      debugPrint('Error saving cloud sync config: $e');
    }
    notifyListeners();
  }

  /// Normalizes a Google Firebase Realtime Database URL to proper REST endpoint format
  String _normalizeFirebaseEndpoint(String inputUrl, String roomId) {
    var url = inputUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    if (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    // If user provided raw host like my-project-default-rtdb.firebaseio.com
    final cleanRoomId = roomId.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    return '$url/tournaments/$cleanRoomId.json';
  }

  /// Tests connectivity to the configured Google Database endpoint
  Future<({bool success, String message})> testConnection({String? customUrl, String? customRoom}) async {
    final targetUrl = (customUrl != null && customUrl.trim().isNotEmpty)
        ? customUrl.trim()
        : effectiveDatabaseUrl;
    final targetRoom = customRoom ?? _config.tournamentRoomId;

    if (targetUrl.trim().isEmpty) {
      return (success: false, message: 'Please enter a valid Google Firebase Database URL.');
    }

    try {
      final endpoint = _normalizeFirebaseEndpoint(targetUrl, targetRoom);
      final uri = Uri.parse(endpoint);

      // Perform a ping / GET request
      final response = await http.get(uri).timeout(const Duration(seconds: 7));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final isLocal = targetUrl.contains('localhost') || targetUrl.contains('127.0.0.1');
        return (
          success: true,
          message: isLocal
              ? 'Connected successfully to Local Database Server! (Chrome & Edge synced)'
              : 'Connected successfully to Google Firebase! (HTTP ${response.statusCode})'
        );
      } else {
        return (
          success: false,
          message: 'Database returned HTTP status ${response.statusCode}: ${response.body.isNotEmpty ? response.body : response.reasonPhrase}'
        );
      }
    } catch (e) {
      return (success: false, message: 'Connection failed: ${e.toString()}');
    }
  }

  /// Returns a clean, dedicated cloud room ID for a specific tournament.
  /// This guarantees that multiple tournaments never overwrite or leak into each other in Firebase!
  String getRoomIdForTournament(String tournamentId, {String? baseRoomId}) {
    final base = (baseRoomId != null && baseRoomId.trim().isNotEmpty)
        ? baseRoomId.trim()
        : (_config.tournamentRoomId.trim().isNotEmpty ? _config.tournamentRoomId.trim() : 'cricket_auction_live');
    final cleanTId = tournamentId.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    if (base.endsWith('_$cleanTId') || base == cleanTId) {
      return base;
    }
    return '${base}_$cleanTId';
  }

  /// Pushes the full auction snapshot to the Google Database
  Future<bool> pushAuctionData(CloudAuctionPayload payload, {String? customRoom}) async {
    final targetUrl = effectiveDatabaseUrl;
    if (targetUrl.isEmpty) {
      _lastError = 'Database URL is not configured';
      notifyListeners();
      return false;
    }

    _isSyncing = true;
    _lastError = null;
    notifyListeners();

    try {
      final targetRoom = customRoom ?? getRoomIdForTournament(payload.tournament.id);
      final endpoint = _normalizeFirebaseEndpoint(targetUrl, targetRoom);
      final uri = Uri.parse(endpoint);

      final bodyJson = json.encode(payload.toMap());
      final response = await http.put(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: bodyJson,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        _config = _config.copyWith(lastSyncedAt: DateTime.now());
        await saveConfig(_config);
        _lastError = null;
        return true;
      } else {
        _lastError = 'Database error (${response.statusCode}): ${response.body}';
        return false;
      }
    } catch (e) {
      _lastError = 'Push failed: $e';
      return false;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Fetches latest auction snapshot from the Google Database
  Future<CloudAuctionPayload?> pullAuctionData({String? customUrl, String? customRoom}) async {
    final targetUrl = (customUrl != null && customUrl.trim().isNotEmpty)
        ? customUrl.trim()
        : effectiveDatabaseUrl;
    final targetRoom = customRoom ?? _config.tournamentRoomId;

    if (targetUrl.trim().isEmpty) return null;

    _isSyncing = true;
    _lastError = null;
    notifyListeners();

    try {
      final endpoint = _normalizeFirebaseEndpoint(targetUrl, targetRoom);
      final uri = Uri.parse(endpoint);

      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.trim() == 'null' || response.body.trim().isEmpty) {
          _lastError = 'No data found at this tournament room in Database.';
          return null;
        }

        final dynamic decoded = json.decode(response.body);
        if (decoded is Map<String, dynamic>) {
          final payload = CloudAuctionPayload.fromMap(decoded);
          _config = _config.copyWith(lastSyncedAt: DateTime.now());
          await saveConfig(_config);
          _lastError = null;
          return payload;
        }
      } else {
        _lastError = 'Database pull error (${response.statusCode}): ${response.body}';
      }
      return null;
    } catch (e) {
      _lastError = 'Pull failed: $e';
      return null;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Uploads or updates an individual player in the cloud database immediately
  Future<bool> registerPlayerOnline(Player player, {String? customRoom}) async {
    final targetUrl = effectiveDatabaseUrl;
    if (targetUrl.isEmpty) return false;
    try {
      final targetRoom = customRoom ?? _config.tournamentRoomId;
      final endpoint = _normalizeFirebaseEndpoint(targetUrl, targetRoom);
      final baseUrl = endpoint.endsWith('.json') ? endpoint.substring(0, endpoint.length - 5) : endpoint;
      final playerEndpoint = '$baseUrl/players/${player.id}.json';
      final uri = Uri.parse(playerEndpoint);

      final response = await http.put(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(player.toMap()),
      ).timeout(const Duration(seconds: 8));

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (e) {
      debugPrint('Error uploading registered player online: $e');
      return false;
    }
  }

  /// Generates the public shareable link for spectators
  String getPublicSpectatorUrl({String? currentOrigin, String? tournamentId}) {
    final base = (currentOrigin != null && currentOrigin.isNotEmpty)
        ? currentOrigin
        : (kIsWeb ? Uri.base.origin : 'http://localhost:8080');
    final room = tournamentId != null
        ? getRoomIdForTournament(tournamentId)
        : _config.tournamentRoomId;
    final tParam = tournamentId != null ? '&tournament=$tournamentId' : '';
    final dbUrl = effectiveDatabaseUrl;
    if (dbUrl.isNotEmpty) {
      final dbEncoded = Uri.encodeComponent(dbUrl);
      return '$base/?mode=spectator$tParam&room=$room&db=$dbEncoded';
    }
    return '$base/?mode=spectator$tParam&room=$room';
  }
}
