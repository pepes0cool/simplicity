class SignupData {
  final int? id;
  final String email;
  final String password;
  final String? googleSignupToken;
  final String? firstName;
  final String? lastName;
  final String? gender;
  final DateTime? dateOfBirth;
  final double? heightCm;
  final double? weightKg;
  final List<String> goals;
  final String? activeType;
  final String? location;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? role;
  final double? latitude;
  final double? longitude;
  final String? profilePictureUrl;

  const SignupData({
    this.id,
    required this.email,
    required this.password,
    this.googleSignupToken,
    this.firstName,
    this.lastName,
    this.gender,
    this.dateOfBirth,
    this.heightCm,
    this.weightKg,
    this.goals = const [],
    this.activeType,
    this.location,
    this.createdAt,
    this.updatedAt,
    this.role,
    this.latitude,
    this.longitude,
    this.profilePictureUrl,
  });

  factory SignupData.initial() => const SignupData(email: '', password: '');

  SignupData copyWith({
    int? id,
    String? email,
    String? password,
    String? googleSignupToken,
    String? firstName,
    String? lastName,
    String? gender,
    DateTime? dateOfBirth,
    double? heightCm,
    double? weightKg,
    List<String>? goals,
    String? activeType,
    String? location,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? role,
    double? latitude,
    double? longitude,
    String? profilePictureUrl,
  }) {
    return SignupData(
      id: id ?? this.id,
      email: email ?? this.email,
      password: password ?? this.password,
      googleSignupToken: googleSignupToken ?? this.googleSignupToken,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      goals: goals ?? this.goals,
      activeType: activeType ?? this.activeType,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      role: role ?? this.role,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      profilePictureUrl: profilePictureUrl ?? this.profilePictureUrl,
    );
  }

  Map<String, dynamic> toSignupOtpPayload() {
    return {
      'first_name': firstName,
      'last_name': lastName,
      'email': email,
      'password': password,
      'gender': gender,
      // Backend expects RFC3339 with timezone; ensure Z is present.
      'date_of_birth': dateOfBirth?.toUtc().toIso8601String(),
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'goals': goals.map(_goalToApi).toList(),
      'active_type': activeType,
      'location': location ?? '',
    };
  }

  Map<String, dynamic> toGoogleSignupPayload() {
    return {
      'signup_token': googleSignupToken,
      'first_name': firstName,
      'last_name': lastName,
      'gender': gender,
      'date_of_birth': dateOfBirth?.toUtc().toIso8601String(),
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'goals': goals.map(_goalToApi).toList(),
      'active_type': activeType,
      'location': location ?? '',
    };
  }

  Map<String, dynamic> toProfileUpdatePayload({
    double? latitude,
    double? longitude,
    String? profilePictureUrl,
  }) {
    return {
      'first_name': firstName ?? '',
      'last_name': lastName ?? '',
      'gender': gender ?? '',
      'date_of_birth': dateOfBirth?.toUtc().toIso8601String(),
      'height_cm': heightCm ?? 0,
      'weight_kg': weightKg ?? 0,
      'goals': goals.map(_goalToApi).toList(),
      'latitude': latitude,
      'longitude': longitude,
      'profile_picture_url': profilePictureUrl ?? '',
    };
  }

  bool get hasUsableCoordinates {
    final latitude = this.latitude;
    final longitude = this.longitude;
    if (latitude == null || longitude == null) return false;
    return latitude != 0 || longitude != 0;
  }
}

String activeTypeFromIndex(int index) {
  switch (index) {
    case 0:
      return 'VERY_ACTIVE';
    case 1:
      return 'MODERATELY ACTIVE';
    case 2:
      return 'LIGHTLY ACTIVE';
    default:
      return 'NOT VERY ACTIVE';
  }
}

String _goalToApi(String goal) {
  switch (goal.toLowerCase()) {
    case 'weight loss':
      return 'WEIGHT_LOSS';
    case 'muscle gain':
      return 'MUSCLE_GAIN';
    case 'improve endurance':
      return 'IMPROVE_ENDURANCE';
    case 'increase flexibility':
      return 'FLEXIBILITY';
    case 'general fitness':
      return 'GENERAL_FITNESS';
    case 'sports performance':
      return 'SPORTS_PERFORMANCE';
    default:
      return goal.toUpperCase().replaceAll(' ', '_');
  }
}
