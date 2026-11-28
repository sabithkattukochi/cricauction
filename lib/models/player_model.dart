import 'dart:convert';
import 'package:flutter/material.dart';

const List<String> kEmojiFontFallback = [
  'Noto Color Emoji',
  'Segoe UI Emoji',
  'Apple Color Emoji',
];

enum PlayingCategory {
  batter('Batter', '🏏', Icons.sports_cricket, 'BAT', Colors.teal),
  bowler('Bowler', '🎳', Icons.sports_baseball, 'BOWL', Colors.deepOrange),
  allrounder('Allrounder', '⚡', Icons.bolt_rounded, 'ALL', Colors.indigo),
  wk('WK', '🧤', Icons.sports_handball_rounded, 'WK', Colors.amber),
  fielder('Fielder', '🎯', Icons.gps_fixed_rounded, 'FLD', Colors.blueGrey);

  final String label;
  final String icon;
  final IconData materialIcon;
  final String shortCode;
  final MaterialColor color;

  const PlayingCategory(this.label, this.icon, this.materialIcon, this.shortCode, this.color);

  Widget buildIconWidget({double size = 16, Color? color}) {
    return Text(
      icon,
      style: TextStyle(
        fontSize: size,
        fontFamilyFallback: kEmojiFontFallback,
      ),
    );
  }

  static PlayingCategory fromString(String value) {
    return PlayingCategory.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase() || e.label.toLowerCase() == value.toLowerCase(),
      orElse: () => PlayingCategory.allrounder,
    );
  }
}

enum JerseySize {
  small('Small', 'S'),
  medium('Medium', 'M'),
  large('Large', 'L'),
  xl('XL', 'XL'),
  xxl('XXL', '2XL'),
  xxxl('XXXL', '3XL'),
  giveLater('Give later', 'TBD');

  final String label;
  final String shortCode;

  const JerseySize(this.label, this.shortCode);

  static JerseySize fromString(String value) {
    return JerseySize.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase() || e.label.toLowerCase() == value.toLowerCase(),
      orElse: () => JerseySize.giveLater,
    );
  }
}

class Player {
  final String id;
  final String name;
  final String? photoBase64;
  final String place;
  final String phoneNumber;
  final String? club;
  final PlayingCategory category;
  final JerseySize jerseySize;
  final String jerseyNumber;
  final DateTime registeredAt;
  final String? battingStyle;
  final String? bowlingStyle;

  Player({
    required this.id,
    required this.name,
    this.photoBase64,
    required this.place,
    required this.phoneNumber,
    this.club,
    required this.category,
    required this.jerseySize,
    required this.jerseyNumber,
    DateTime? registeredAt,
    this.battingStyle,
    this.bowlingStyle,
  }) : registeredAt = registeredAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'photoBase64': photoBase64,
      'place': place,
      'phoneNumber': phoneNumber,
      'club': club,
      'category': category.name,
      'jerseySize': jerseySize.name,
      'jerseyNumber': jerseyNumber,
      'registeredAt': registeredAt.toIso8601String(),
      'battingStyle': battingStyle,
      'bowlingStyle': bowlingStyle,
    };
  }

  factory Player.fromMap(Map<String, dynamic> map) {
    return Player(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      photoBase64: map['photoBase64'],
      place: map['place'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      club: map['club'],
      category: PlayingCategory.fromString(map['category'] ?? 'allrounder'),
      jerseySize: JerseySize.fromString(map['jerseySize'] ?? 'giveLater'),
      jerseyNumber: map['jerseyNumber']?.toString() ?? '',
      registeredAt: map['registeredAt'] != null 
          ? DateTime.tryParse(map['registeredAt']) ?? DateTime.now() 
          : DateTime.now(),
      battingStyle: map['battingStyle'],
      bowlingStyle: map['bowlingStyle'],
    );
  }

  String toJson() => json.encode(toMap());

  factory Player.fromJson(String source) => Player.fromMap(json.decode(source));

  Player copyWith({
    String? id,
    String? name,
    String? photoBase64,
    String? place,
    String? phoneNumber,
    String? club,
    PlayingCategory? category,
    JerseySize? jerseySize,
    String? jerseyNumber,
    DateTime? registeredAt,
    String? battingStyle,
    String? bowlingStyle,
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      photoBase64: photoBase64 ?? this.photoBase64,
      place: place ?? this.place,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      club: club ?? this.club,
      category: category ?? this.category,
      jerseySize: jerseySize ?? this.jerseySize,
      jerseyNumber: jerseyNumber ?? this.jerseyNumber,
      registeredAt: registeredAt ?? this.registeredAt,
      battingStyle: battingStyle ?? this.battingStyle,
      bowlingStyle: bowlingStyle ?? this.bowlingStyle,
    );
  }
}

