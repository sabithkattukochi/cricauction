import 'dart:convert';

class TournamentInfo {
  final String name;
  final String? logoBase64;
  final String venue;
  final DateTime startDate;
  final DateTime endDate;
  final String? organizer;
  final String? contactPhone;

  TournamentInfo({
    required this.name,
    this.logoBase64,
    required this.venue,
    required this.startDate,
    required this.endDate,
    this.organizer,
    this.contactPhone,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'logoBase64': logoBase64,
      'venue': venue,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'organizer': organizer,
      'contactPhone': contactPhone,
    };
  }

  factory TournamentInfo.fromMap(Map<String, dynamic> map) {
    return TournamentInfo(
      name: map['name'] ?? 'Cricket Premier League 2026',
      logoBase64: map['logoBase64'],
      venue: map['venue'] ?? 'Jawaharlal Nehru International Stadium',
      startDate: map['startDate'] != null
          ? DateTime.tryParse(map['startDate']) ?? DateTime.now()
          : DateTime.now(),
      endDate: map['endDate'] != null
          ? DateTime.tryParse(map['endDate']) ?? DateTime.now().add(const Duration(days: 7))
          : DateTime.now().add(const Duration(days: 7)),
      organizer: map['organizer'],
      contactPhone: map['contactPhone'],
    );
  }

  String toJson() => json.encode(toMap());

  factory TournamentInfo.fromJson(String source) => TournamentInfo.fromMap(json.decode(source));

  TournamentInfo copyWith({
    String? name,
    String? logoBase64,
    String? venue,
    DateTime? startDate,
    DateTime? endDate,
    String? organizer,
    String? contactPhone,
  }) {
    return TournamentInfo(
      name: name ?? this.name,
      logoBase64: logoBase64 ?? this.logoBase64,
      venue: venue ?? this.venue,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      organizer: organizer ?? this.organizer,
      contactPhone: contactPhone ?? this.contactPhone,
    );
  }

  static TournamentInfo defaultTournament() {
    final now = DateTime.now();
    return TournamentInfo(
      name: 'Kerala Cricket Championship 2026',
      venue: 'Jawaharlal Nehru International Stadium, Kochi',
      startDate: now.add(const Duration(days: 3)),
      endDate: now.add(const Duration(days: 10)),
      organizer: 'Kerala Cricket Association',
      contactPhone: '9847000111',
    );
  }
}

