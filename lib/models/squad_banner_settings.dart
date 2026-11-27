import 'dart:convert';

class SquadBannerDisplaySettings {
  final bool showPhoto;
  final bool showName;
  final bool showPlace;
  final bool showCategory;
  final bool showSoldAmount;
  final bool showJerseyNumber;
  final bool showJerseySize;
  final bool showClub;
  final bool showTournamentLogo;
  final String themeStyle; // 'classic_green', 'golden_dark', 'clean_light'

  const SquadBannerDisplaySettings({
    this.showPhoto = true,
    this.showName = true,
    this.showPlace = true,
    this.showCategory = true,
    this.showSoldAmount = true,
    this.showJerseyNumber = true,
    this.showJerseySize = false,
    this.showClub = true,
    this.showTournamentLogo = true,
    this.themeStyle = 'classic_green',
  });

  SquadBannerDisplaySettings copyWith({
    bool? showPhoto,
    bool? showName,
    bool? showPlace,
    bool? showCategory,
    bool? showSoldAmount,
    bool? showJerseyNumber,
    bool? showJerseySize,
    bool? showClub,
    bool? showTournamentLogo,
    String? themeStyle,
  }) {
    return SquadBannerDisplaySettings(
      showPhoto: showPhoto ?? this.showPhoto,
      showName: showName ?? this.showName,
      showPlace: showPlace ?? this.showPlace,
      showCategory: showCategory ?? this.showCategory,
      showSoldAmount: showSoldAmount ?? this.showSoldAmount,
      showJerseyNumber: showJerseyNumber ?? this.showJerseyNumber,
      showJerseySize: showJerseySize ?? this.showJerseySize,
      showClub: showClub ?? this.showClub,
      showTournamentLogo: showTournamentLogo ?? this.showTournamentLogo,
      themeStyle: themeStyle ?? this.themeStyle,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'showPhoto': showPhoto,
      'showName': showName,
      'showPlace': showPlace,
      'showCategory': showCategory,
      'showSoldAmount': showSoldAmount,
      'showJerseyNumber': showJerseyNumber,
      'showJerseySize': showJerseySize,
      'showClub': showClub,
      'showTournamentLogo': showTournamentLogo,
      'themeStyle': themeStyle,
    };
  }

  factory SquadBannerDisplaySettings.fromMap(Map<String, dynamic> map) {
    return SquadBannerDisplaySettings(
      showPhoto: map['showPhoto'] ?? true,
      showName: map['showName'] ?? true,
      showPlace: map['showPlace'] ?? true,
      showCategory: map['showCategory'] ?? true,
      showSoldAmount: map['showSoldAmount'] ?? true,
      showJerseyNumber: map['showJerseyNumber'] ?? true,
      showJerseySize: map['showJerseySize'] ?? false,
      showClub: map['showClub'] ?? true,
      showTournamentLogo: map['showTournamentLogo'] ?? true,
      themeStyle: map['themeStyle'] ?? 'classic_green',
    );
  }

  String toJson() => json.encode(toMap());

  factory SquadBannerDisplaySettings.fromJson(String source) =>
      SquadBannerDisplaySettings.fromMap(json.decode(source));
}
