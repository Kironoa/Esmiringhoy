class SearchResult {
  final String type;
  final String id;
  final String title;
  final String? subtitle;
  final String? imagePath;

  const SearchResult({
    required this.type,
    required this.id,
    required this.title,
    this.subtitle,
    this.imagePath,
  });
}

typedef SearchFetcher = Future<List<SearchResult>> Function(String query);

class GlobalSearch {
  final SearchFetcher plans;
  final SearchFetcher expenses;
  final SearchFetcher notes;
  final SearchFetcher albums;
  final SearchFetcher photos;
  final SearchFetcher memories;
  final SearchFetcher audio;

  const GlobalSearch({
    required this.plans,
    required this.expenses,
    required this.notes,
    required this.albums,
    required this.photos,
    required this.memories,
    required this.audio,
  });

  Future<List<SearchResult>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final futures = [
      plans(q),
      expenses(q),
      notes(q),
      albums(q),
      photos(q),
      memories(q),
      audio(q),
    ];
    final settled = await Future.wait(futures, eagerError: false);
    final results = <SearchResult>[];
    for (final list in settled) {
      results.addAll(list);
    }
    return results;
  }
}

SearchResult planResult(
  String id,
  String title, {
  String? subtitle,
  String? imagePath,
}) => SearchResult(
  type: 'Plan',
  id: id,
  title: title,
  subtitle: subtitle,
  imagePath: imagePath,
);

SearchResult expenseResult(
  String id,
  String title, {
  String? subtitle,
  String? imagePath,
}) => SearchResult(
  type: 'Expense',
  id: id,
  title: title,
  subtitle: subtitle,
  imagePath: imagePath,
);

SearchResult noteResult(
  String id,
  String title, {
  String? subtitle,
  String? imagePath,
}) => SearchResult(
  type: 'Note',
  id: id,
  title: title,
  subtitle: subtitle,
  imagePath: imagePath,
);

SearchResult albumResult(
  String id,
  String title, {
  String? subtitle,
  String? imagePath,
}) => SearchResult(
  type: 'Album',
  id: id,
  title: title,
  subtitle: subtitle,
  imagePath: imagePath,
);

SearchResult photoResult(
  String id,
  String title, {
  String? subtitle,
  String? imagePath,
}) => SearchResult(
  type: 'Photo',
  id: id,
  title: title,
  subtitle: subtitle,
  imagePath: imagePath,
);

SearchResult memoryResult(
  String id,
  String title, {
  String? subtitle,
  String? imagePath,
}) => SearchResult(
  type: 'Memory',
  id: id,
  title: title,
  subtitle: subtitle,
  imagePath: imagePath,
);

SearchResult audioResult(
  String id,
  String title, {
  String? subtitle,
  String? imagePath,
}) => SearchResult(
  type: 'Audio',
  id: id,
  title: title,
  subtitle: subtitle,
  imagePath: imagePath,
);
