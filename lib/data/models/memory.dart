class Memory {
  final String id;
  String title;
  DateTime date;
  String? description;
  String? coverPhoto;
  String? location;
  String? planId;
  final DateTime createdAt;

  Memory({
    required this.id,
    required this.title,
    required this.date,
    this.description,
    this.coverPhoto,
    this.location,
    this.planId,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'date': date.millisecondsSinceEpoch,
    'description': description,
    'cover_photo': coverPhoto,
    'location': location,
    'plan_id': planId,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory Memory.fromMap(Map<String, Object?> m) => Memory(
    id: m['id'] as String,
    title: m['title'] as String,
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
    description: m['description'] as String?,
    coverPhoto: m['cover_photo'] as String?,
    location: m['location'] as String?,
    planId: m['plan_id'] as String?,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
  );
}
