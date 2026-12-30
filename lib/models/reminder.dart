enum ReminderTriggerType { arrive, leave }

enum ReminderPriority { low, medium, high }

enum ReminderStatus { active, completed }

class Reminder {
  const Reminder({
    required this.id,
    required this.userId,
    required this.title,
    this.notes = '',
    required this.placeName,
    required this.latitude,
    required this.longitude,
    this.radius = 150,
    required this.triggerType,
    this.category = 'General',
    this.priority = ReminderPriority.medium,
    this.status = ReminderStatus.active,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String notes;
  final String placeName;
  final double latitude;
  final double longitude;
  final double radius;
  final ReminderTriggerType triggerType;
  final String category;
  final ReminderPriority priority;
  final ReminderStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  Reminder copyWith({
    String? id,
    String? userId,
    String? title,
    String? notes,
    String? placeName,
    double? latitude,
    double? longitude,
    double? radius,
    ReminderTriggerType? triggerType,
    String? category,
    ReminderPriority? priority,
    ReminderStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Reminder(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      placeName: placeName ?? this.placeName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radius: radius ?? this.radius,
      triggerType: triggerType ?? this.triggerType,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'title': title,
      'notes': notes,
      'placeName': placeName,
      'latitude': latitude,
      'longitude': longitude,
      'radius': radius,
      'triggerType': triggerType.name,
      'category': category,
      'priority': priority.name,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory Reminder.fromMap(String id, Map<String, dynamic> map) {
    return Reminder(
      id: id,
      userId: map['userId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      notes: map['notes'] as String? ?? '',
      placeName: map['placeName'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      radius: (map['radius'] as num?)?.toDouble() ?? 150.0,
      triggerType: ReminderTriggerType.values.firstWhere(
        (e) => e.name == map['triggerType'],
        orElse: () => ReminderTriggerType.arrive,
      ),
      category: map['category'] as String? ?? 'General',
      priority: ReminderPriority.values.firstWhere(
        (e) => e.name == map['priority'],
        orElse: () => ReminderPriority.medium,
      ),
      status: ReminderStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => ReminderStatus.active,
      ),
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
