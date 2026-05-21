enum PersonalizationSuggestionType {
  macroAdjustment,
  workoutAdjustment,
  adherenceCoaching,
  unknown,
}

enum PersonalizationSuggestionStatus { pending, accepted, rejected, dismissed }

enum PersonalizationSuggestionOutcome { accepted, rejected, dismissed }

class PersonalizationMetricChip {
  final String label;
  final String value;

  const PersonalizationMetricChip({required this.label, required this.value});
}

class PersonalizationSuggestion {
  final int id;
  final int userId;
  final PersonalizationSuggestionType type;
  final String rawType;
  final String title;
  final String body;
  final Map<String, dynamic> payload;
  final PersonalizationSuggestionStatus status;
  final DateTime? createdAt;
  final DateTime? resolvedAt;
  final String? outcomeReason;
  final DateTime? respondedAt;
  final DateTime? updatedAt;

  const PersonalizationSuggestion({
    required this.id,
    required this.userId,
    required this.type,
    required this.rawType,
    required this.title,
    required this.body,
    required this.payload,
    required this.status,
    this.createdAt,
    this.resolvedAt,
    this.outcomeReason,
    this.respondedAt,
    this.updatedAt,
  });

  factory PersonalizationSuggestion.fromMap(Map<String, dynamic> map) {
    final rawType = _stringValue(map['suggestion_type']);
    return PersonalizationSuggestion(
      id: _intValue(map['id']),
      userId: _intValue(map['user_id']),
      type: _parseType(rawType),
      rawType: rawType,
      title: _stringValue(map['title']),
      body: _stringValue(map['body']),
      payload: _mapValue(map['payload']),
      status: _parseStatus(_stringValue(map['status'])),
      createdAt: _dateTimeValue(map['created_at']),
      resolvedAt: _dateTimeValue(map['resolved_at']),
      outcomeReason: _nullableStringValue(map['outcome_reason']),
      respondedAt: _dateTimeValue(map['responded_at']),
      updatedAt: _dateTimeValue(map['updated_at']),
    );
  }

  bool get isPending => status == PersonalizationSuggestionStatus.pending;

  bool get isResolved => !isPending;

  String get typeLabel {
    switch (type) {
      case PersonalizationSuggestionType.macroAdjustment:
        return 'Nutrition intelligence';
      case PersonalizationSuggestionType.workoutAdjustment:
        return 'Training load';
      case PersonalizationSuggestionType.adherenceCoaching:
        return 'Consistency coaching';
      case PersonalizationSuggestionType.unknown:
        return 'AI personalization';
    }
  }

  String get coachHeadline {
    switch (type) {
      case PersonalizationSuggestionType.macroAdjustment:
        return 'AI nutrition adjustment';
      case PersonalizationSuggestionType.workoutAdjustment:
        return 'AI training adjustment';
      case PersonalizationSuggestionType.adherenceCoaching:
        return 'AI adherence coaching';
      case PersonalizationSuggestionType.unknown:
        return 'AI coach recommendation';
    }
  }

  String get statusLabel {
    switch (status) {
      case PersonalizationSuggestionStatus.pending:
        return 'Pending';
      case PersonalizationSuggestionStatus.accepted:
        return 'Applied';
      case PersonalizationSuggestionStatus.rejected:
        return 'Rejected';
      case PersonalizationSuggestionStatus.dismissed:
        return 'Dismissed';
    }
  }

  String get whyText {
    switch (type) {
      case PersonalizationSuggestionType.macroAdjustment:
        return _macroWhyText();
      case PersonalizationSuggestionType.workoutAdjustment:
        return _workoutWhyText();
      case PersonalizationSuggestionType.adherenceCoaching:
        return _adherenceWhyText();
      case PersonalizationSuggestionType.unknown:
        return body.isNotEmpty
            ? body
            : 'Your AI coach generated this from your latest training, nutrition, and progress signals.';
    }
  }

  List<PersonalizationMetricChip> get metricChips {
    switch (type) {
      case PersonalizationSuggestionType.macroAdjustment:
        return [
          if (_doubleValue(payload['weight_delta_pct']) != null)
            PersonalizationMetricChip(
              label: 'Weight trend',
              value:
                  '${_formatPercentNumber(_doubleValue(payload['weight_delta_pct'])!)}%',
            ),
          if (_doubleValue(payload['adherence_score']) != null)
            PersonalizationMetricChip(
              label: 'Adherence',
              value: _formatRatioAsPercent(
                _doubleValue(payload['adherence_score'])!,
              ),
            ),
          if (_intValueOrNull(payload['suggested_target']) != null)
            PersonalizationMetricChip(
              label: 'Target',
              value:
                  '${_formatInt(_intValueOrNull(payload['suggested_target'])!)} kcal',
            ),
        ];
      case PersonalizationSuggestionType.workoutAdjustment:
        return [
          if (_intValueOrNull(payload['sessions_done']) != null &&
              _intValueOrNull(payload['sessions_target']) != null)
            PersonalizationMetricChip(
              label: 'Sessions',
              value:
                  '${_intValueOrNull(payload['sessions_done'])}/${_intValueOrNull(payload['sessions_target'])}',
            ),
          if (_doubleValue(payload['completion_ratio']) != null)
            PersonalizationMetricChip(
              label: 'Completion',
              value: _formatRatioAsPercent(
                _doubleValue(payload['completion_ratio'])!,
              ),
            ),
        ];
      case PersonalizationSuggestionType.adherenceCoaching:
        return [
          if (_doubleValue(payload['adherence_score']) != null)
            PersonalizationMetricChip(
              label: 'Adherence',
              value: _formatRatioAsPercent(
                _doubleValue(payload['adherence_score'])!,
              ),
            ),
          if (_intValueOrNull(payload['logged_days']) != null)
            PersonalizationMetricChip(
              label: 'Logged',
              value: '${_intValueOrNull(payload['logged_days'])} days',
            ),
        ];
      case PersonalizationSuggestionType.unknown:
        return const [];
    }
  }

  String _macroWhyText() {
    final trend = _doubleValue(payload['weight_delta_pct']);
    final adherence = _doubleValue(payload['adherence_score']);
    final currentTarget = _intValueOrNull(payload['current_target']);
    final suggestedTarget = _intValueOrNull(payload['suggested_target']);
    final parts = <String>[];

    if (trend != null) {
      parts.add(
        'Your weight trend is nearly flat at ${_formatPercentNumber(trend)}%',
      );
    } else {
      parts.add('Your recent body-weight trend suggests progress has slowed');
    }
    if (adherence != null) {
      parts.add(
        'you still show ${_formatRatioAsPercent(adherence)} nutrition adherence',
      );
    }
    if (currentTarget != null && suggestedTarget != null) {
      parts.add(
        'so the coach recommends moving from ${_formatInt(currentTarget)} kcal to ${_formatInt(suggestedTarget)} kcal',
      );
    } else {
      parts.add('so the coach recommends a small calorie target adjustment');
    }
    return '${parts.join(', ')}.';
  }

  String _workoutWhyText() {
    final done = _intValueOrNull(payload['sessions_done']);
    final target = _intValueOrNull(payload['sessions_target']);
    final completion = _doubleValue(payload['completion_ratio']);
    if (done != null && target != null && completion != null) {
      return 'You completed $done of $target planned sessions, a ${_formatRatioAsPercent(completion)} completion rate, so your AI coach is tuning training volume to protect consistency and recovery.';
    }
    return 'Your recent training completion pattern suggests the plan should adjust volume so the next block feels achievable.';
  }

  String _adherenceWhyText() {
    final adherence = _doubleValue(payload['adherence_score']);
    final loggedDays = _intValueOrNull(payload['logged_days']);
    if (adherence != null && loggedDays != null) {
      return 'Your AI coach detected ${_formatRatioAsPercent(adherence)} adherence across $loggedDays logged days, so it recommends simplifying the plan to rebuild momentum.';
    }
    return 'Your recent logging rhythm suggests the plan should become simpler and easier to follow.';
  }
}

String personalizationOutcomeValue(PersonalizationSuggestionOutcome outcome) {
  switch (outcome) {
    case PersonalizationSuggestionOutcome.accepted:
      return 'accepted';
    case PersonalizationSuggestionOutcome.rejected:
      return 'rejected';
    case PersonalizationSuggestionOutcome.dismissed:
      return 'dismissed';
  }
}

PersonalizationSuggestionType _parseType(String value) {
  switch (value) {
    case 'macro_adjustment':
      return PersonalizationSuggestionType.macroAdjustment;
    case 'workout_adjustment':
      return PersonalizationSuggestionType.workoutAdjustment;
    case 'adherence_coaching':
      return PersonalizationSuggestionType.adherenceCoaching;
    default:
      return PersonalizationSuggestionType.unknown;
  }
}

PersonalizationSuggestionStatus _parseStatus(String value) {
  switch (value) {
    case 'accepted':
      return PersonalizationSuggestionStatus.accepted;
    case 'rejected':
      return PersonalizationSuggestionStatus.rejected;
    case 'dismissed':
      return PersonalizationSuggestionStatus.dismissed;
    default:
      return PersonalizationSuggestionStatus.pending;
  }
}

int _intValue(dynamic value) => _intValueOrNull(value) ?? 0;

int? _intValueOrNull(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? _doubleValue(dynamic value) {
  if (value is double) return value;
  if (value is int) return value.toDouble();
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

String _stringValue(dynamic value) => value?.toString().trim() ?? '';

String? _nullableStringValue(dynamic value) {
  final text = _stringValue(value);
  return text.isEmpty ? null : text;
}

Map<String, dynamic> _mapValue(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

DateTime? _dateTimeValue(dynamic value) {
  if (value is DateTime) return value;
  if (value is String && value.trim().isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
}

String _formatRatioAsPercent(double value) => '${(value * 100).round()}%';

String _formatPercentNumber(double value) {
  final fixed = value.toStringAsFixed(2);
  return fixed
      .replaceFirst(RegExp(r'\.0+$'), '')
      .replaceFirst(RegExp(r'0$'), '');
}

String _formatInt(int value) {
  final text = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final remaining = text.length - i;
    buffer.write(text[i]);
    if (remaining > 1 && remaining % 3 == 1) buffer.write(',');
  }
  return buffer.toString();
}
