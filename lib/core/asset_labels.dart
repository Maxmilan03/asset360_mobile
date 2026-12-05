// How an asset is named on a row (the web's rule): the NAME is the title; the ids are a small grey line under it.

/// The title of an asset row: its name, else its code (asset tag), else its id. Blank values count as missing.
String assetTitle({String? name, String? code, required String id}) {
  for (final v in [name, code]) {
    final t = v?.trim();
    if (t != null && t.isNotEmpty) return t;
  }
  return id;
}

/// The grey id line under the title, "AR000001 · c30000a3f570 · C30000A3F570" (asset id · code · tag): missing / blank
/// parts are skipped; null when nothing is left.
String? assetIdLine(Iterable<String?> parts) {
  final kept = [
    for (final p in parts)
      if (p != null && p.trim().isNotEmpty) p.trim(),
  ];
  return kept.isEmpty ? null : kept.join(' · ');
}
