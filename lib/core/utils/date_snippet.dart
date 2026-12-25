/// Safely truncates a date/time string (for example an ISO-8601 timestamp)
/// without throwing when the value is null, empty, or shorter than [length].
String formatDateSnippet(
  String? value, {
  int length = 10,
  String fallback = '',
}) {
  if (value == null) return fallback;
  final trimmed = value.trim();
  if (trimmed.isEmpty) return fallback;
  if (trimmed.length <= length) return trimmed;
  return trimmed.substring(0, length);
}
