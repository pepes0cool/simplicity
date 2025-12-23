class ExerciseSummary {
  final String id;
  final String name;
  final String? level;
  final String? category;
  final String? equipment;
  final String? imageUrl;

  const ExerciseSummary({
    required this.id,
    required this.name,
    this.level,
    this.category,
    this.equipment,
    this.imageUrl,
  });

  factory ExerciseSummary.fromMap(Map<String, dynamic> json) {
    return ExerciseSummary(
      id: _stringValue(json['id']),
      name: _stringValue(json['name']),
      level: _stringOrNull(json['level']),
      category: _stringOrNull(json['category']),
      equipment: _stringOrNull(json['equipment']),
      imageUrl: _stringOrNull(json['image_url']) ?? _stringOrNull(json['imageUrl']),
    );
  }
}

class ExerciseDetail {
  final String id;
  final String name;
  final String? force;
  final String? level;
  final String? mechanic;
  final String? equipment;
  final String? category;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
  final List<String> instructions;
  final String? imageUrl;
  final List<String> images;

  const ExerciseDetail({
    required this.id,
    required this.name,
    this.force,
    this.level,
    this.mechanic,
    this.equipment,
    this.category,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.instructions,
    this.imageUrl,
    required this.images,
  });

  factory ExerciseDetail.fromMap(Map<String, dynamic> json) {
    return ExerciseDetail(
      id: _stringValue(json['id']),
      name: _stringValue(json['name']),
      force: _stringOrNull(json['force']),
      level: _stringOrNull(json['level']),
      mechanic: _stringOrNull(json['mechanic']),
      equipment: _stringOrNull(json['equipment']),
      category: _stringOrNull(json['category']),
      primaryMuscles: _stringList(json['primaryMuscles']),
      secondaryMuscles: _stringList(json['secondaryMuscles']),
      instructions: _stringList(json['instructions']),
      imageUrl: _stringOrNull(json['image_url']) ?? _stringOrNull(json['imageUrl']),
      images: _stringList(json['images']),
    );
  }
}

String _stringValue(dynamic value) {
  if (value == null) return '';
  return value.toString();
}

String? _stringOrNull(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

List<String> _stringList(dynamic value) {
  if (value is List) {
    return value.map((item) => item.toString()).toList();
  }
  return const [];
}
