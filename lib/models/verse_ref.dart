class VerseRef {
  final int surah;
  final int ayah;

  const VerseRef(this.surah, this.ayah);

  String get key => '$surah:$ayah';

  static VerseRef parse(String key) {
    final parts = key.split(':');
    return VerseRef(int.parse(parts[0]), int.parse(parts[1]));
  }

  @override
  bool operator ==(Object other) =>
      other is VerseRef && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);

  @override
  String toString() => key;
}
