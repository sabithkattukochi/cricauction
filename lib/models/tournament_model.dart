import 'dart:convert';

class TournamentSponsor {
  final String id;
  final String name;
  final String category; // 'Title Sponsor', 'Powered By', 'Associate Sponsor', 'Beverage Partner', 'Jersey Partner'
  final String? logoBase64;

  TournamentSponsor({
    String? id,
    required this.name,
    this.category = 'Associate Sponsor',
    this.logoBase64,
  }) : id = id ?? 'sponsor_${DateTime.now().millisecondsSinceEpoch}';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'logoBase64': logoBase64,
    };
  }

  factory TournamentSponsor.fromMap(Map<String, dynamic> map) {
    return TournamentSponsor(
      id: map['id']?.toString() ?? 'sponsor_${DateTime.now().millisecondsSinceEpoch}',
      name: map['name'] ?? '',
      category: map['category'] ?? 'Associate Sponsor',
      logoBase64: map['logoBase64'],
    );
  }

  TournamentSponsor copyWith({
    String? id,
    String? name,
    String? category,
    String? logoBase64,
  }) {
    return TournamentSponsor(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      logoBase64: logoBase64 ?? this.logoBase64,
    );
  }
}

class TournamentInfo {
  final String id;
  final String name;
  final String? logoBase64;
  final String venue;
  final DateTime startDate;
  final DateTime endDate;
  final String? organizer;
  final String? contactPhone;
  final double registrationFee;
  final bool isOpenForRegistration;
  final String? rules;
  final String? titleSponsor;
  final String? titleSponsorLogo;
  final List<TournamentSponsor> sponsors;

  TournamentInfo({
    String? id,
    required this.name,
    this.logoBase64,
    required this.venue,
    required this.startDate,
    required this.endDate,
    this.organizer,
    this.contactPhone,
    this.registrationFee = 0.0,
    this.isOpenForRegistration = true,
    this.rules,
    this.titleSponsor,
    this.titleSponsorLogo,
    List<TournamentSponsor>? sponsors,
  })  : id = id ?? 'default_tournament',
        sponsors = sponsors ?? [];

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'logoBase64': logoBase64,
      'venue': venue,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'organizer': organizer,
      'contactPhone': contactPhone,
      'registrationFee': registrationFee,
      'isOpenForRegistration': isOpenForRegistration,
      'rules': rules,
      'titleSponsor': titleSponsor,
      'titleSponsorLogo': titleSponsorLogo,
      'sponsors': sponsors.map((s) => s.toMap()).toList(),
    };
  }

  factory TournamentInfo.fromMap(Map<String, dynamic> map) {
    return TournamentInfo(
      id: map['id']?.toString() ?? 'default_tournament',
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
      registrationFee: (map['registrationFee'] as num?)?.toDouble() ?? 0.0,
      isOpenForRegistration: map['isOpenForRegistration'] ?? true,
      rules: map['rules'],
      titleSponsor: map['titleSponsor'],
      titleSponsorLogo: map['titleSponsorLogo'],
      sponsors: map['sponsors'] != null
          ? (map['sponsors'] as List).map((s) => TournamentSponsor.fromMap(s)).toList()
          : [],
    );
  }

  String toJson() => json.encode(toMap());

  factory TournamentInfo.fromJson(String source) => TournamentInfo.fromMap(json.decode(source));

  TournamentInfo copyWith({
    String? id,
    String? name,
    String? logoBase64,
    String? venue,
    DateTime? startDate,
    DateTime? endDate,
    String? organizer,
    String? contactPhone,
    double? registrationFee,
    bool? isOpenForRegistration,
    String? rules,
    String? titleSponsor,
    String? titleSponsorLogo,
    List<TournamentSponsor>? sponsors,
  }) {
    return TournamentInfo(
      id: id ?? this.id,
      name: name ?? this.name,
      logoBase64: logoBase64 ?? this.logoBase64,
      venue: venue ?? this.venue,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      organizer: organizer ?? this.organizer,
      contactPhone: contactPhone ?? this.contactPhone,
      registrationFee: registrationFee ?? this.registrationFee,
      isOpenForRegistration: isOpenForRegistration ?? this.isOpenForRegistration,
      rules: rules ?? this.rules,
      titleSponsor: titleSponsor ?? this.titleSponsor,
      titleSponsorLogo: titleSponsorLogo ?? this.titleSponsorLogo,
      sponsors: sponsors ?? List.from(this.sponsors),
    );
  }

  static TournamentInfo defaultTournament() {
    final now = DateTime.now();
    return TournamentInfo(
      id: 'default_tournament',
      name: 'Kerala Cricket Championship 2026',
      venue: 'Jawaharlal Nehru International Stadium, Kochi',
      startDate: now.add(const Duration(days: 3)),
      endDate: now.add(const Duration(days: 10)),
      organizer: 'Kerala Cricket Association',
      contactPhone: '9847000111',
      registrationFee: 0.0,
      isOpenForRegistration: true,
      rules: 'Standard T20 Cricket Tournament rules apply.',
      titleSponsor: 'Malabar Gold & Diamonds',
      sponsors: [
        TournamentSponsor(
          id: 'sp_1',
          name: 'Red Bull',
          category: 'Beverage Partner',
        ),
        TournamentSponsor(
          id: 'sp_2',
          name: 'SG Cricket',
          category: 'Kit & Equipment Partner',
        ),
      ],
    );
  }
}
