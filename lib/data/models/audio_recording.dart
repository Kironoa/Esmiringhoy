class AudioRecording {
  final String id;
  String title;
  final String path;
  final int durationMs;
  String? planId;
  String? memoryId;
  final DateTime createdAt;

  AudioRecording({
    required this.id,
    required this.title,
    required this.path,
    required this.durationMs,
    this.planId,
    this.memoryId,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'path': path,
    'duration_ms': durationMs,
    'plan_id': planId,
    'memory_id': memoryId,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory AudioRecording.fromMap(Map<String, Object?> m) => AudioRecording(
    id: m['id'] as String,
    title: m['title'] as String,
    path: m['path'] as String,
    durationMs: m['duration_ms'] as int? ?? 0,
    planId: m['plan_id'] as String?,
    memoryId: m['memory_id'] as String?,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
  );
}
