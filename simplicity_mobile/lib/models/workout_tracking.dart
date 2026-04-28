class WorkoutTrackingExerciseConfig {
  final String exercise;
  final Map<String, dynamic> thresholds;
  final List<Map<String, dynamic>> formRules;

  const WorkoutTrackingExerciseConfig({
    required this.exercise,
    required this.thresholds,
    required this.formRules,
  });

  factory WorkoutTrackingExerciseConfig.fromMap(Map<String, dynamic> map) {
    return WorkoutTrackingExerciseConfig(
      exercise: map['exercise']?.toString() ?? '',
      thresholds: (map['thresholds'] as Map?)
              ?.map((k, v) => MapEntry(k.toString(), v)) ??
          const {},
      formRules: (map['form_rules'] as List?)
              ?.whereType<Map>()
              .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
              .toList() ??
          const [],
    );
  }
}

class WorkoutTrackingConfig {
  final String version;
  final String updatedAt;
  final List<WorkoutTrackingExerciseConfig> items;

  const WorkoutTrackingConfig({
    required this.version,
    required this.updatedAt,
    required this.items,
  });

  factory WorkoutTrackingConfig.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'] as List? ?? const [];
    return WorkoutTrackingConfig(
      version: map['version']?.toString() ?? '',
      updatedAt: map['updated_at']?.toString() ?? '',
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(WorkoutTrackingExerciseConfig.fromMap)
          .toList(),
    );
  }
}

class WorkoutTrackingSessionSummary {
  final int totalReps;
  final int durationMs;
  final double avgFps;

  const WorkoutTrackingSessionSummary({
    required this.totalReps,
    required this.durationMs,
    required this.avgFps,
  });

  factory WorkoutTrackingSessionSummary.fromMap(Map<String, dynamic> map) {
    return WorkoutTrackingSessionSummary(
      totalReps: _parseInt(map['total_reps']) ?? 0,
      durationMs: _parseInt(map['duration_ms']) ?? 0,
      avgFps: _parseDouble(map['avg_fps']) ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() => {
        'total_reps': totalReps,
        'duration_ms': durationMs,
        'avg_fps': avgFps,
      };
}

class WorkoutTrackingSession {
  final String clientSessionId;
  final String exercise;
  final String startedAt;
  final String endedAt;
  final String configVersion;
  final WorkoutTrackingSessionSummary summary;
  final List<Map<String, dynamic>>? timeline;
  final Map<String, dynamic>? kpis;

  const WorkoutTrackingSession({
    required this.clientSessionId,
    required this.exercise,
    required this.startedAt,
    required this.endedAt,
    required this.configVersion,
    required this.summary,
    this.timeline,
    this.kpis,
  });

  factory WorkoutTrackingSession.fromMap(Map<String, dynamic> map) {
    return WorkoutTrackingSession(
      clientSessionId: map['client_session_id']?.toString() ?? '',
      exercise: map['exercise']?.toString() ?? '',
      startedAt: map['started_at']?.toString() ?? '',
      endedAt: map['ended_at']?.toString() ?? '',
      configVersion: map['config_version']?.toString() ?? '',
      summary: WorkoutTrackingSessionSummary.fromMap(
        (map['summary'] as Map<String, dynamic>?) ?? const {},
      ),
      timeline: (map['timeline'] as List?)
          ?.whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .toList(),
      kpis: (map['kpis'] as Map?)
          ?.map((k, v) => MapEntry(k.toString(), v)),
    );
  }

  Map<String, dynamic> toMap() => {
        'client_session_id': clientSessionId,
        'exercise': exercise,
        'started_at': startedAt,
        'ended_at': endedAt,
        'config_version': configVersion,
        'summary': summary.toMap(),
        if (timeline != null) 'timeline': timeline,
        if (kpis != null) 'kpis': kpis,
      };
}

class WorkoutTrackingSessionUpsertResult {
  final String status;
  final int cursor;
  final String sessionId;

  const WorkoutTrackingSessionUpsertResult({
    required this.status,
    required this.cursor,
    required this.sessionId,
  });

  factory WorkoutTrackingSessionUpsertResult.fromMap(
      Map<String, dynamic> map) {
    return WorkoutTrackingSessionUpsertResult(
      status: map['status']?.toString() ?? '',
      cursor: _parseInt(map['cursor']) ?? 0,
      sessionId: map['session_id']?.toString() ?? '',
    );
  }
}

class WorkoutTrackingSyncItem {
  final int cursor;
  final String updatedAt;
  final WorkoutTrackingSession payload;

  const WorkoutTrackingSyncItem({
    required this.cursor,
    required this.updatedAt,
    required this.payload,
  });

  factory WorkoutTrackingSyncItem.fromMap(Map<String, dynamic> map) {
    return WorkoutTrackingSyncItem(
      cursor: _parseInt(map['cursor']) ?? 0,
      updatedAt: map['updated_at']?.toString() ?? '',
      payload: WorkoutTrackingSession.fromMap(
        (map['payload'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}

class WorkoutTrackingSyncResult {
  final int nextCursor;
  final List<WorkoutTrackingSyncItem> items;

  const WorkoutTrackingSyncResult({
    required this.nextCursor,
    required this.items,
  });

  factory WorkoutTrackingSyncResult.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'] as List? ?? const [];
    return WorkoutTrackingSyncResult(
      nextCursor: _parseInt(map['next_cursor']) ?? 0,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(WorkoutTrackingSyncItem.fromMap)
          .toList(),
    );
  }
}

int? _parseInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  return int.tryParse(v.toString());
}

double? _parseDouble(dynamic v) {
  if (v == null) return null;
  if (v is double) return v;
  return double.tryParse(v.toString());
}
