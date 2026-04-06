class AppNotificationActor {
  final int id;
  final String name;

  const AppNotificationActor({required this.id, required this.name});

  factory AppNotificationActor.fromMap(Map<String, dynamic> json) {
    return AppNotificationActor(
      id: _intOrZero(json['id']),
      name: _stringOrEmpty(json['name']),
    );
  }
}

class AppNotificationEntity {
  final String type;
  final int id;

  const AppNotificationEntity({required this.type, required this.id});

  factory AppNotificationEntity.fromMap(Map<String, dynamic> json) {
    return AppNotificationEntity(
      type: _stringOrEmpty(json['type']),
      id: _intOrZero(json['id']),
    );
  }
}

enum AppNotificationPriority { high, normal, low }

class AppNotificationItem {
  final int id;
  final String type;
  final String title;
  final String body;
  final AppNotificationPriority priority;
  final bool isRead;
  final DateTime createdAt;
  final DateTime? readAt;
  final AppNotificationActor? actor;
  final AppNotificationEntity? entity;
  final String? deepLink;
  final String? imageUrl;

  const AppNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.priority,
    required this.isRead,
    required this.createdAt,
    this.readAt,
    this.actor,
    this.entity,
    this.deepLink,
    this.imageUrl,
  });

  bool get isHighPriority => priority == AppNotificationPriority.high;

  AppNotificationItem copyWith({bool? isRead, DateTime? readAt}) {
    return AppNotificationItem(
      id: id,
      type: type,
      title: title,
      body: body,
      priority: priority,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
      readAt: readAt ?? this.readAt,
      actor: actor,
      entity: entity,
      deepLink: deepLink,
      imageUrl: imageUrl,
    );
  }

  factory AppNotificationItem.fromMap(Map<String, dynamic> json) {
    final actorJson = json['actor'];
    final entityJson = json['entity'];

    return AppNotificationItem(
      id: _intOrZero(json['id']),
      type: _stringOrEmpty(json['type']),
      title: _stringOrEmpty(json['title']),
      body: _stringOrEmpty(json['body']),
      priority: _parsePriority(json['priority']),
      isRead: _boolOrFalse(json['is_read']),
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
      readAt: DateTime.tryParse(json['read_at']?.toString() ?? ''),
      actor: actorJson is Map<String, dynamic>
          ? AppNotificationActor.fromMap(actorJson)
          : null,
      entity: entityJson is Map<String, dynamic>
          ? AppNotificationEntity.fromMap(entityJson)
          : null,
      deepLink: _stringOrNull(json['deep_link']),
      imageUrl: _stringOrNull(json['image_url']),
    );
  }
}

class AppNotificationInboxPage {
  final List<AppNotificationItem> items;
  final int page;
  final int pageSize;
  final int total;
  final int unreadCount;

  const AppNotificationInboxPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.unreadCount,
  });

  const AppNotificationInboxPage.empty()
    : items = const [],
      page = 1,
      pageSize = 20,
      total = 0,
      unreadCount = 0;

  factory AppNotificationInboxPage.fromDataMap(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(AppNotificationItem.fromMap)
              .toList(growable: false)
        : const <AppNotificationItem>[];

    return AppNotificationInboxPage(
      items: items,
      page: _intOrDefault(json['page'], fallback: 1),
      pageSize: _intOrDefault(json['page_size'], fallback: 20),
      total: _intOrDefault(json['total'], fallback: items.length),
      unreadCount: _intOrDefault(json['unread_count'], fallback: 0),
    );
  }
}

AppNotificationPriority _parsePriority(dynamic value) {
  switch (value?.toString().toLowerCase()) {
    case 'high':
      return AppNotificationPriority.high;
    case 'low':
      return AppNotificationPriority.low;
    default:
      return AppNotificationPriority.normal;
  }
}

int _intOrZero(dynamic value) {
  return _intOrDefault(value, fallback: 0);
}

int _intOrDefault(dynamic value, {required int fallback}) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

bool _boolOrFalse(dynamic value) {
  if (value is bool) return value;
  final lower = value?.toString().toLowerCase();
  return lower == 'true' || lower == '1';
}

String _stringOrEmpty(dynamic value) {
  return value?.toString() ?? '';
}

String? _stringOrNull(dynamic value) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty) return null;
  return text;
}
