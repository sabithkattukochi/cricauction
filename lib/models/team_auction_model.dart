import 'dart:convert';
import 'player_model.dart';

class BoughtPlayerInfo {
  final Player player;
  final double bidAmount;
  final DateTime boughtAt;
  final String? squadRole; // 'captain', 'vice_captain', 'icon', or null
  final bool isDirectDraft; // True if drafted directly without auction

  BoughtPlayerInfo({
    required this.player,
    required this.bidAmount,
    DateTime? boughtAt,
    this.squadRole,
    this.isDirectDraft = false,
  }) : boughtAt = boughtAt ?? DateTime.now();

  bool get isCaptain => squadRole == 'captain';
  bool get isViceCaptain => squadRole == 'vice_captain';
  bool get isIconPlayer => squadRole == 'icon';

  String get roleDisplay {
    if (isCaptain) return 'Captain (C)';
    if (isViceCaptain) return 'Vice-Captain (VC)';
    if (isIconPlayer) return 'Icon Player (ICON)';
    return '';
  }

  String get roleShortCode {
    if (isCaptain) return 'C';
    if (isViceCaptain) return 'VC';
    if (isIconPlayer) return 'ICON';
    return '';
  }

  BoughtPlayerInfo copyWith({
    Player? player,
    double? bidAmount,
    DateTime? boughtAt,
    String? squadRole,
    bool? isDirectDraft,
    bool clearRole = false,
  }) {
    return BoughtPlayerInfo(
      player: player ?? this.player,
      bidAmount: bidAmount ?? this.bidAmount,
      boughtAt: boughtAt ?? this.boughtAt,
      squadRole: clearRole ? null : (squadRole ?? this.squadRole),
      isDirectDraft: isDirectDraft ?? this.isDirectDraft,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'player': player.toMap(),
      'bidAmount': bidAmount,
      'boughtAt': boughtAt.toIso8601String(),
      'squadRole': squadRole,
      'isDirectDraft': isDirectDraft,
    };
  }

  factory BoughtPlayerInfo.fromMap(Map<String, dynamic> map) {
    return BoughtPlayerInfo(
      player: Player.fromMap(map['player']),
      bidAmount: (map['bidAmount'] is num) ? (map['bidAmount'] as num).toDouble() : 0.0,
      boughtAt: map['boughtAt'] != null ? DateTime.tryParse(map['boughtAt']) ?? DateTime.now() : DateTime.now(),
      squadRole: map['squadRole'],
      isDirectDraft: map['isDirectDraft'] ?? false,
    );
  }
}

class AuctionTeam {
  final String id;
  final String name;
  final String? logoBase64;
  final String? ownerName;
  final String? iconPlayer;
  final String? shortCode;
  final String? colorHex;
  final double totalPurse;
  final int requiredPlayers;
  final double minBasePrice;
  final List<BoughtPlayerInfo> boughtPlayers;

  AuctionTeam({
    required this.id,
    required this.name,
    this.logoBase64,
    this.ownerName,
    this.iconPlayer,
    this.shortCode,
    this.colorHex,
    this.totalPurse = 100000.0, // Default 1,00,000 pts
    this.requiredPlayers = 11,   // Default 11 players per squad
    this.minBasePrice = 1000.0,  // Default 1,000 min base price
    List<BoughtPlayerInfo>? boughtPlayers,
  }) : boughtPlayers = boughtPlayers ?? [];

  double get totalSpent {
    return boughtPlayers.fold(0.0, (sum, item) => sum + item.bidAmount);
  }

  double get balance {
    return totalPurse - totalSpent;
  }

  int get slotsRemaining {
    final remaining = requiredPlayers - boughtPlayers.length;
    return remaining > 0 ? remaining : 0;
  }

  /// Calculates the official IPL-style Maximum Bid Allowed:
  /// MaxBid = Balance - ((SlotsRemaining - 1) * MinBasePrice)
  double get maxBidAllowed {
    if (balance <= 0) return 0.0;
    if (slotsRemaining <= 1) {
      return balance;
    }
    final reserveForOthers = (slotsRemaining - 1) * minBasePrice;
    final maxBid = balance - reserveForOthers;
    return maxBid > 0 ? maxBid : 0.0;
  }

  bool canBid(double amount) {
    if (slotsRemaining <= 0) return false;
    return amount <= maxBidAllowed;
  }

  AuctionTeam copyWith({
    String? id,
    String? name,
    String? logoBase64,
    String? ownerName,
    String? iconPlayer,
    String? shortCode,
    String? colorHex,
    double? totalPurse,
    int? requiredPlayers,
    double? minBasePrice,
    List<BoughtPlayerInfo>? boughtPlayers,
    bool clearLogo = false,
  }) {
    return AuctionTeam(
      id: id ?? this.id,
      name: name ?? this.name,
      logoBase64: clearLogo ? null : (logoBase64 ?? this.logoBase64),
      ownerName: ownerName ?? this.ownerName,
      iconPlayer: iconPlayer ?? this.iconPlayer,
      shortCode: shortCode ?? this.shortCode,
      colorHex: colorHex ?? this.colorHex,
      totalPurse: totalPurse ?? this.totalPurse,
      requiredPlayers: requiredPlayers ?? this.requiredPlayers,
      minBasePrice: minBasePrice ?? this.minBasePrice,
      boughtPlayers: boughtPlayers ?? List.from(this.boughtPlayers),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'logoBase64': logoBase64,
      'ownerName': ownerName,
      'iconPlayer': iconPlayer,
      'shortCode': shortCode,
      'colorHex': colorHex,
      'totalPurse': totalPurse,
      'requiredPlayers': requiredPlayers,
      'minBasePrice': minBasePrice,
      'boughtPlayers': boughtPlayers.map((b) => b.toMap()).toList(),
    };
  }

  factory AuctionTeam.fromMap(Map<String, dynamic> map) {
    return AuctionTeam(
      id: map['id'] ?? '',
      name: map['name'] ?? 'Team',
      logoBase64: map['logoBase64'],
      ownerName: map['ownerName'],
      iconPlayer: map['iconPlayer'],
      shortCode: map['shortCode'],
      colorHex: map['colorHex'],
      totalPurse: (map['totalPurse'] is num) ? (map['totalPurse'] as num).toDouble() : 100000.0,
      requiredPlayers: map['requiredPlayers'] ?? 11,
      minBasePrice: (map['minBasePrice'] is num) ? (map['minBasePrice'] as num).toDouble() : 1000.0,
      boughtPlayers: map['boughtPlayers'] != null
          ? (map['boughtPlayers'] as List).map((i) => BoughtPlayerInfo.fromMap(i)).toList()
          : [],
    );
  }

  String toJson() => json.encode(toMap());

  factory AuctionTeam.fromJson(String source) => AuctionTeam.fromMap(json.decode(source));

  static List<AuctionTeam> defaultTeams() {
    return [
      AuctionTeam(id: 'team_1', name: 'Kochi Tuskers', ownerName: 'IndiCommandos', iconPlayer: 'Icon Batter', shortCode: 'KT', totalPurse: 100000.0, requiredPlayers: 11, minBasePrice: 1000.0),
      AuctionTeam(id: 'team_2', name: 'Calicut Royals', ownerName: 'Malabar Ventures', iconPlayer: 'Icon Bowler', shortCode: 'CR', totalPurse: 100000.0, requiredPlayers: 11, minBasePrice: 1000.0),
      AuctionTeam(id: 'team_3', name: 'Trivandrum Strikers', ownerName: 'Capital Sports', iconPlayer: 'Icon Allrounder', shortCode: 'TS', totalPurse: 100000.0, requiredPlayers: 11, minBasePrice: 1000.0),
      AuctionTeam(id: 'team_4', name: 'Malabar Super Kings', ownerName: 'Super Kings Cricket', iconPlayer: 'Icon WK', shortCode: 'MSK', totalPurse: 100000.0, requiredPlayers: 11, minBasePrice: 1000.0),
    ];
  }
}
