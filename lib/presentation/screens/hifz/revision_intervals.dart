/// Pure list operations behind the revision-interval editor.
///
/// The schedule is a list of positive day gaps kept in strictly ascending
/// order (see `RevisionScheduler.normalizeIntervals`). Keeping the editing
/// rules here makes them testable without mounting a widget.
abstract final class RevisionIntervals {
  /// Whether [values] is non-empty and strictly ascending.
  static bool isAscending(List<int> values) {
    if (values.isEmpty) return false;
    for (var index = 1; index < values.length; index++) {
      if (values[index] <= values[index - 1]) return false;
    }
    return true;
  }

  /// Whether [days] is already part of [values].
  static bool contains(List<int> values, int days) => values.contains(days);

  /// Inserts [days] keeping the list ascending. Non-positive values and
  /// duplicates leave the list unchanged.
  static List<int> add(List<int> values, int days) {
    if (days <= 0 || values.contains(days)) return List<int>.of(values);
    return List<int>.of(values)..add(days)..sort();
  }

  /// Removes the entry at [index]; out-of-range indices are ignored.
  static List<int> removeAt(List<int> values, int index) {
    if (index < 0 || index >= values.length) return List<int>.of(values);
    return List<int>.of(values)..removeAt(index);
  }

  /// Swaps the entry at [index] with the one before it.
  static List<int> moveUp(List<int> values, int index) =>
      _swap(values, index, index - 1);

  /// Swaps the entry at [index] with the one after it.
  static List<int> moveDown(List<int> values, int index) =>
      _swap(values, index, index + 1);

  static List<int> _swap(List<int> values, int from, int to) {
    final next = List<int>.of(values);
    if (from < 0 || to < 0 || from >= next.length || to >= next.length) {
      return next;
    }
    final value = next[from];
    next[from] = next[to];
    next[to] = value;
    return next;
  }
}
