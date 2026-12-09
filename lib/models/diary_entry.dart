class DiaryEntry {
  int? id;
  String date;        // "2026-12-09", one entry per day
  String transcript;  // raw text from your voice
  String summary;     // AI summary (empty until Part 4)
  String language;    // "en" or "hi"
  String createdAt;   // ISO time string
  String updatedAt;   // ISO time string

  DiaryEntry({
    this.id,
    required this.date,
    required this.transcript,
    required this.summary,
    required this.language,
    required this.createdAt,
    required this.updatedAt,
  });

  // Object -> Map, used when saving to the database
  Map<String, dynamic> toMap() {
    Map<String, dynamic> map = {
      'date': date,
      'transcript': transcript,
      'summary': summary,
      'language': language,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
    if (id != null) {
      map['id'] = id;
    }
    return map;
  }

  // Map -> Object, used when reading from the database
  static DiaryEntry fromMap(Map<String, dynamic> map) {
    return DiaryEntry(
      id: map['id'],
      date: map['date'],
      transcript: map['transcript'],
      summary: map['summary'],
      language: map['language'],
      createdAt: map['created_at'],
      updatedAt: map['updated_at'],
    );
  }
}
