class Album {
  final String id;
  String name;
  final DateTime createdAt;

  Album({required this.id, required this.name, required this.createdAt});

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory Album.fromMap(Map<String, Object?> m) => Album(
    id: m['id'] as String,
    name: m['name'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
  );
}

class Photo {
  final String id;
  String path;
  String? caption;
  DateTime? takenAt;
  String? albumId;
  String? planId;
  String? memoryId;
  bool isVideo;
  final DateTime createdAt;

  Photo({
    required this.id,
    required this.path,
    this.caption,
    this.takenAt,
    this.albumId,
    this.planId,
    this.memoryId,
    this.isVideo = false,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'path': path,
    'caption': caption,
    'taken_at': takenAt?.millisecondsSinceEpoch,
    'album_id': albumId,
    'plan_id': planId,
    'memory_id': memoryId,
    'is_video': isVideo ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory Photo.fromMap(Map<String, Object?> m) => Photo(
    id: m['id'] as String,
    path: m['path'] as String,
    caption: m['caption'] as String?,
    takenAt: m['taken_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(m['taken_at'] as int),
    albumId: m['album_id'] as String?,
    planId: m['plan_id'] as String?,
    memoryId: m['memory_id'] as String?,
    isVideo: (m['is_video'] as int? ?? 0) == 1,
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
  );
}
