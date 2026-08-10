import 'enums.dart';

class Plan {
  final String id;
  final String title;
  String? coverImage;
  final DateTime startDate;
  DateTime? endDate;
  String? startTime;
  String? endTime;
  String? location;
  String? description;
  double estimatedBudget;
  PlanStatus status;
  bool isArchived;
  final DateTime createdAt;
  DateTime updatedAt;

  Plan({
    required this.id,
    required this.title,
    this.coverImage,
    required this.startDate,
    this.endDate,
    this.startTime,
    this.endTime,
    this.location,
    this.description,
    this.estimatedBudget = 0,
    this.status = PlanStatus.planned,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isCompleted => status == PlanStatus.completed;

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'cover_image': coverImage,
    'start_date': startDate.millisecondsSinceEpoch,
    'end_date': endDate?.millisecondsSinceEpoch,
    'start_time': startTime,
    'end_time': endTime,
    'location': location,
    'description': description,
    'estimated_budget': estimatedBudget,
    'status': status.dbValue,
    'is_archived': isArchived ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
  };

  factory Plan.fromMap(Map<String, Object?> m) => Plan(
    id: m['id'] as String,
    title: m['title'] as String,
    coverImage: m['cover_image'] as String?,
    startDate: DateTime.fromMillisecondsSinceEpoch(m['start_date'] as int),
    endDate: m['end_date'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(m['end_date'] as int),
    startTime: m['start_time'] as String?,
    endTime: m['end_time'] as String?,
    location: m['location'] as String?,
    description: m['description'] as String?,
    estimatedBudget: (m['estimated_budget'] as num?)?.toDouble() ?? 0,
    status: PlanStatusX.fromDb(m['status'] as String),
    isArchived: (m['is_archived'] as int? ?? 0) == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
  );

  Plan copyWith({
    String? title,
    String? coverImage,
    DateTime? startDate,
    DateTime? endDate,
    String? startTime,
    String? endTime,
    String? location,
    String? description,
    double? estimatedBudget,
    PlanStatus? status,
    bool? isArchived,
    DateTime? updatedAt,
  }) => Plan(
    id: id,
    title: title ?? this.title,
    coverImage: coverImage ?? this.coverImage,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    startTime: startTime ?? this.startTime,
    endTime: endTime ?? this.endTime,
    location: location ?? this.location,
    description: description ?? this.description,
    estimatedBudget: estimatedBudget ?? this.estimatedBudget,
    status: status ?? this.status,
    isArchived: isArchived ?? this.isArchived,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

class ScheduleItem {
  final String id;
  final String planId;
  String? time;
  String title;
  String? description;
  int sortOrder;

  ScheduleItem({
    required this.id,
    required this.planId,
    this.time,
    required this.title,
    this.description,
    required this.sortOrder,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'plan_id': planId,
    'time': time,
    'title': title,
    'description': description,
    'sort_order': sortOrder,
  };

  factory ScheduleItem.fromMap(Map<String, Object?> m) => ScheduleItem(
    id: m['id'] as String,
    planId: m['plan_id'] as String,
    time: m['time'] as String?,
    title: m['title'] as String,
    description: m['description'] as String?,
    sortOrder: m['sort_order'] as int,
  );
}

class ChecklistItem {
  final String id;
  final String planId;
  String text;
  bool isDone;
  int sortOrder;

  ChecklistItem({
    required this.id,
    required this.planId,
    required this.text,
    required this.isDone,
    required this.sortOrder,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'plan_id': planId,
    'text': text,
    'is_done': isDone ? 1 : 0,
    'sort_order': sortOrder,
  };

  factory ChecklistItem.fromMap(Map<String, Object?> m) => ChecklistItem(
    id: m['id'] as String,
    planId: m['plan_id'] as String,
    text: m['text'] as String,
    isDone: (m['is_done'] as int? ?? 0) == 1,
    sortOrder: m['sort_order'] as int,
  );

  ChecklistItem copyWithDone(bool done) => ChecklistItem(
    id: id,
    planId: planId,
    text: text,
    isDone: done,
    sortOrder: sortOrder,
  );
}
