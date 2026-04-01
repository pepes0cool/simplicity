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
      level: _facetLabel(
        json['level'],
        preferredKeys: const ['experience_level', 'level'],
      ),
      category: _facetLabel(
        json['category'],
        preferredKeys: const ['exercise_category_detail', 'category'],
      ),
      equipment: _facetLabel(
        json['equipment'],
        preferredKeys: const ['exercise_equipment', 'equipment'],
      ),
      imageUrl:
          _stringOrNull(json['image_url']) ?? _stringOrNull(json['imageUrl']),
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
      imageUrl:
          _stringOrNull(json['image_url']) ?? _stringOrNull(json['imageUrl']),
      images: _stringList(json['images']),
    );
  }
}

String _stringValue(dynamic value) {
  if (value == null) return '';
  return value.toString();
}

String? _facetLabel(dynamic value, {required List<String> preferredKeys}) {
  final extracted = _extractFacetValue(value, preferredKeys: preferredKeys);
  final raw = _stringOrNull(extracted);
  if (raw == null) return null;
  return _humanizeFacetLabel(raw);
}

dynamic _extractFacetValue(
  dynamic value, {
  required List<String> preferredKeys,
}) {
  if (value == null) return null;
  if (value is Map) {
    final isValid = value['valid'];
    if (isValid is bool && !isValid) return null;
    for (final key in preferredKeys) {
      final extracted = _extractFacetValue(
        value[key],
        preferredKeys: preferredKeys,
      );
      if (extracted != null) return extracted;
    }
    for (final key in const ['value', 'label', 'name', 'detail']) {
      final extracted = _extractFacetValue(
        value[key],
        preferredKeys: preferredKeys,
      );
      if (extracted != null) return extracted;
    }
    for (final entry in value.entries) {
      final key = entry.key.toString().toLowerCase();
      if (key == 'valid') continue;
      final extracted = _extractFacetValue(
        entry.value,
        preferredKeys: preferredKeys,
      );
      if (extracted != null) return extracted;
    }
    return null;
  }
  if (value is List) {
    for (final item in value) {
      final extracted = _extractFacetValue(item, preferredKeys: preferredKeys);
      if (extracted != null) return extracted;
    }
    return null;
  }
  if (value is String) {
    final fromMapLike = _extractMapLikeStringValue(
      value,
      preferredKeys: preferredKeys,
    );
    return fromMapLike ?? value;
  }
  return value;
}

String? _extractMapLikeStringValue(
  String text, {
  required List<String> preferredKeys,
}) {
  final trimmed = text.trim();
  if (!(trimmed.startsWith('{') && trimmed.endsWith('}'))) return null;

  final body = trimmed.substring(1, trimmed.length - 1);
  final matches = RegExp(r'([A-Za-z0-9_]+)\s*:\s*([^,}]+)').allMatches(body);
  if (matches.isEmpty) return null;

  final values = <String, String>{};
  for (final match in matches) {
    final key = (match.group(1) ?? '').trim().toLowerCase();
    final value = (match.group(2) ?? '').trim();
    if (key.isNotEmpty && value.isNotEmpty) {
      values[key] = value;
    }
  }

  final isValid = values['valid']?.toLowerCase();
  if (isValid == 'false') return null;

  for (final key in preferredKeys) {
    final hit = values[key.toLowerCase()];
    if (hit != null && hit.isNotEmpty) return hit;
  }
  for (final fallback in const ['value', 'label', 'name', 'detail']) {
    final hit = values[fallback];
    if (hit != null && hit.isNotEmpty) return hit;
  }
  for (final entry in values.entries) {
    if (entry.key == 'valid') continue;
    return entry.value;
  }
  return null;
}

String _humanizeFacetLabel(String text) {
  final normalized = text
      .replaceAll('_', ' ')
      .replaceAll('-', ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
  if (normalized.isEmpty) return normalized;

  return normalized
      .split(' ')
      .map((word) {
        final upper = word.toUpperCase();
        if (word == upper && word.length <= 4) return upper;
        final lower = word.toLowerCase();
        return '${lower[0].toUpperCase()}${lower.substring(1)}';
      })
      .join(' ');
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
