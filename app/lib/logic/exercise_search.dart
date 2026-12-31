import '../data/models.dart';

final _spaces = RegExp(r'\s+');
final _notLetterOrDigit = RegExp(r'[^\p{L}\p{M}\p{N}]', unicode: true);

/// Exercises whose name holds every word of [searchText], in any order, by name. Hyphens, apostrophes and a plural s
/// or es don't count, so "pull up" finds Pull-ups. Only in [area], unless nothing there matches: then in every area.
List<Exercise> searchExercises(Iterable<Exercise> exercises, String searchText, {Area? area}) {
  final words = [for (final word in searchText.trim().toLowerCase().split(_spaces)) _withoutPlural(_lettersOnly(word))];
  final matches = [
    for (final exercise in exercises)
      if (words.every(_lettersOnly(exercise.name.toLowerCase()).contains)) exercise,
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  final matchesInArea = matches.where((exercise) => area == null || exercise.area == area).toList();
  final isSearching = searchText.trim().isNotEmpty;
  return matchesInArea.isEmpty && isSearching ? matches : matchesInArea;
}

String _lettersOnly(String text) => text.replaceAll(_notLetterOrDigit, '');

String _withoutPlural(String word) {
  if (word.length > 4 && word.endsWith('es')) return word.substring(0, word.length - 2);
  if (word.length > 2 && word.endsWith('s')) return word.substring(0, word.length - 1);
  return word;
}
