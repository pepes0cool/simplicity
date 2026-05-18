class BodyMetricsResponse {
  final List<BodyMetricPoint> points;
  final BodyMetricsSummary summary;

  const BodyMetricsResponse({required this.points, required this.summary});

  factory BodyMetricsResponse.fromMap(Map<String, dynamic> json) {
    return BodyMetricsResponse(
      points: _mapList(json['points']).map(BodyMetricPoint.fromMap).toList(),
      summary: BodyMetricsSummary.fromMap(_mapValue(json['summary'])),
    );
  }
}

class BodyMetricPoint {
  final int id;
  final double heightCm;
  final double weightKg;
  final String source;
  final DateTime recordedAt;

  const BodyMetricPoint({
    required this.id,
    required this.heightCm,
    required this.weightKg,
    required this.source,
    required this.recordedAt,
  });

  factory BodyMetricPoint.fromMap(Map<String, dynamic> json) {
    return BodyMetricPoint(
      id: _intValue(json['id']),
      heightCm: _doubleValue(json['height_cm']),
      weightKg: _doubleValue(json['weight_kg']),
      source: _stringValue(json['source']),
      recordedAt: _dateValue(json['recorded_at']),
    );
  }
}

class BodyMetricsSummary {
  final double startWeightKg;
  final double endWeightKg;
  final double deltaKg;
  final String trend;
  final String suggestion;

  const BodyMetricsSummary({
    required this.startWeightKg,
    required this.endWeightKg,
    required this.deltaKg,
    required this.trend,
    required this.suggestion,
  });

  factory BodyMetricsSummary.fromMap(Map<String, dynamic> json) {
    return BodyMetricsSummary(
      startWeightKg: _doubleValue(json['start_weight_kg']),
      endWeightKg: _doubleValue(json['end_weight_kg']),
      deltaKg: _doubleValue(json['delta_kg']),
      trend: _stringValue(json['trend']),
      suggestion: _stringValue(json['suggestion']),
    );
  }
}

Map<String, dynamic> _mapValue(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, value) => MapEntry(key.toString(), value));
  }
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _mapList(Object? value) {
  if (value is List) {
    return value
        .whereType<Map>()
        .map(
          (item) => item.map((key, value) => MapEntry(key.toString(), value)),
        )
        .toList();
  }
  return const [];
}

String _stringValue(Object? value) => value?.toString() ?? '';

int _intValue(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double _doubleValue(Object? value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

DateTime _dateValue(Object? value) {
  return DateTime.tryParse(value?.toString() ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);
}
