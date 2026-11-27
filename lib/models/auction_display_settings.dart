import 'dart:convert';

class PostSpinDisplaySettings {
  final bool showPhoto;
  final bool showSlNo;
  final bool showName;
  final bool showCategory;
  final bool showPlace;
  final bool showJerseyNumber;
  final bool showPhoneNumber;
  final bool showClub;
  final bool showJerseySize;

  const PostSpinDisplaySettings({
    this.showPhoto = true,
    this.showSlNo = true,
    this.showName = true,
    this.showCategory = true,
    this.showPlace = true,
    this.showJerseyNumber = true,
    this.showPhoneNumber = false,
    this.showClub = true,
    this.showJerseySize = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'showPhoto': showPhoto,
      'showSlNo': showSlNo,
      'showName': showName,
      'showCategory': showCategory,
      'showPlace': showPlace,
      'showJerseyNumber': showJerseyNumber,
      'showPhoneNumber': showPhoneNumber,
      'showClub': showClub,
      'showJerseySize': showJerseySize,
    };
  }

  factory PostSpinDisplaySettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const PostSpinDisplaySettings();
    return PostSpinDisplaySettings(
      showPhoto: map['showPhoto'] as bool? ?? true,
      showSlNo: map['showSlNo'] as bool? ?? true,
      showName: map['showName'] as bool? ?? true,
      showCategory: map['showCategory'] as bool? ?? true,
      showPlace: map['showPlace'] as bool? ?? true,
      showJerseyNumber: map['showJerseyNumber'] as bool? ?? true,
      showPhoneNumber: map['showPhoneNumber'] as bool? ?? false,
      showClub: map['showClub'] as bool? ?? true,
      showJerseySize: map['showJerseySize'] as bool? ?? true,
    );
  }

  String toJson() => json.encode(toMap());

  factory PostSpinDisplaySettings.fromJson(String source) {
    try {
      return PostSpinDisplaySettings.fromMap(json.decode(source) as Map<String, dynamic>);
    } catch (_) {
      return const PostSpinDisplaySettings();
    }
  }

  PostSpinDisplaySettings copyWith({
    bool? showPhoto,
    bool? showSlNo,
    bool? showName,
    bool? showCategory,
    bool? showPlace,
    bool? showJerseyNumber,
    bool? showPhoneNumber,
    bool? showClub,
    bool? showJerseySize,
  }) {
    return PostSpinDisplaySettings(
      showPhoto: showPhoto ?? this.showPhoto,
      showSlNo: showSlNo ?? this.showSlNo,
      showName: showName ?? this.showName,
      showCategory: showCategory ?? this.showCategory,
      showPlace: showPlace ?? this.showPlace,
      showJerseyNumber: showJerseyNumber ?? this.showJerseyNumber,
      showPhoneNumber: showPhoneNumber ?? this.showPhoneNumber,
      showClub: showClub ?? this.showClub,
      showJerseySize: showJerseySize ?? this.showJerseySize,
    );
  }
}

