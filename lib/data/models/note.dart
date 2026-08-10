class Note {
  final String id;
  String title;
  String content;
  bool isPinned;
  int colorIndex;
  String? planId;
  String? memoryId;
  final DateTime createdAt;
  DateTime updatedAt;

  Note({
    required this.id,
    required this.title,
    required this.content,
    this.isPinned = false,
    this.colorIndex = 0,
    this.planId,
    this.memoryId,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'content': content,
    'is_pinned': isPinned ? 1 : 0,
    'color': colorIndex,
    'plan_id': planId,
    'memory_id': memoryId,
    'created_at': createdAt.millisecondsSinceEpoch,
    'updated_at': updatedAt.millisecondsSinceEpoch,
  };

  factory Note.fromMap(Map<String, Object?> m) => Note(
    id: m['id'] as String,
    title: m['title'] as String,
    content: m['content'] as String,
    isPinned: (m['is_pinned'] as int? ?? 0) == 1,
    colorIndex: m['color'] as int? ?? 0,
    planId: m['plan_id'] as String?,
    memoryId: m['memory_id'] as String?,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(m['updated_at'] as int),
  );
}

class NoteImage {
  final String id;
  final String noteId;
  String path;
  int sortOrder;

  NoteImage({
    required this.id,
    required this.noteId,
    required this.path,
    required this.sortOrder,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'note_id': noteId,
    'path': path,
    'sort_order': sortOrder,
  };

  factory NoteImage.fromMap(Map<String, Object?> m) => NoteImage(
    id: m['id'] as String,
    noteId: m['note_id'] as String,
    path: m['path'] as String,
    sortOrder: m['sort_order'] as int,
  );
}
