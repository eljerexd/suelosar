/// Removes release identifiers from update copy shown to the user.
///
/// Version and build values remain available to the updater's internal state;
/// this helper is only for strings rendered by the updater interface.
String sanitizeWindowsUpdateUiText(String text) {
  final withoutVersions = text.replaceAll(_versionPattern, 'esta versión');
  final withoutBuildNumbers = withoutVersions.replaceAll(
    _buildNumberPattern,
    'compilación actual',
  );
  return withoutBuildNumbers
      .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
      .replaceAll(RegExp(r'\s+([,.;:])'), r'$1')
      .trim();
}

final RegExp _versionPattern = RegExp(
  r'\bv?(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?\b',
  caseSensitive: false,
);

final RegExp _buildNumberPattern = RegExp(
  r'\b(?:build(?:\s*(?:number|no\.?))?|compilaci[oó]n(?:\s*(?:n[uú]mero|nro\.?))?)\s*[:#]?\s*\d+\b',
  caseSensitive: false,
);
