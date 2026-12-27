/// Validation and case-insensitive normalization for user-supplied HTTP
/// request headers (shared by custom LLM providers and MCP servers).
abstract final class HttpHeaderRules {
  static final _namePattern = RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$");

  /// RFC 9110 field value characters (HTAB, SP, VCHAR, obs-text): rejects
  /// CR/LF, other ASCII control characters (0x00–0x08, 0x0B–0x1F, 0x7F),
  /// and non-Latin-1 code units that `dart:io` `HttpClient` refuses.
  static final _valuePattern = RegExp(r'^[\t\x20-\x7E\x80-\xFF]+$');

  /// Transport-level headers callers must not override.
  static const forbiddenNames = {
    'host',
    'content-length',
    'transfer-encoding',
    'connection',
    'keep-alive',
    'te',
    'trailer',
    'upgrade',
    'proxy-connection',
  };

  /// Whether [name] is an allowed RFC 9110 field name.
  static bool isHeaderName(String name) =>
      _namePattern.hasMatch(name) && !forbiddenNames.contains(name.toLowerCase());

  /// Whether [value] (trimmed) is a valid, non-empty HTTP header value.
  static bool isHeaderValue(String value) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty && _valuePattern.hasMatch(trimmed);
  }

  /// Merges [base] and [override] case-insensitively, keeping the last
  /// spelling and value for colliding names.
  static Map<String, String> merge(
    Map<String, String>? base,
    Map<String, String>? override,
  ) {
    final out = <String, String>{};
    void putAll(Map<String, String>? map) {
      if (map == null) return;
      for (final MapEntry(:key, :value) in map.entries) {
        out.removeWhere((k, _) => k.toLowerCase() == key.toLowerCase());
        out[key] = value;
      }
    }

    putAll(base);
    putAll(override);
    return out;
  }

  /// Extracts complete, valid headers from in-progress rows (skipping
  /// half-typed or invalid rows, keeping the last entry on case-insensitive
  /// name collisions). For live probing while the user is still typing.
  static Map<String, String> parseComplete(Iterable<({String name, String value})> rows) {
    final out = <String, String>{};
    for (final row in rows) {
      final name = row.name.trim(), value = row.value.trim();
      if (!isHeaderName(name) || !isHeaderValue(value)) continue;
      out.removeWhere((k, _) => k.toLowerCase() == name.toLowerCase());
      out[name] = value;
    }
    return out;
  }

  /// Validates every non-empty row strictly, returning null if any row has
  /// an invalid/forbidden name, invalid/empty value, or case-insensitive
  /// duplicate name. Empty rows (both name and value blank) are skipped.
  static Map<String, String>? parseStrict(Iterable<({String name, String value})> rows) {
    final out = <String, String>{};
    for (final row in rows) {
      final name = row.name.trim(), value = row.value.trim();
      if (name.isEmpty && value.isEmpty) continue;
      if (!isHeaderName(name) ||
          !isHeaderValue(value) ||
          out.keys.any((k) => k.toLowerCase() == name.toLowerCase())) {
        return null;
      }
      out[name] = value;
    }
    return out;
  }
}
