/// Símbolo de carta que se muestra al usuario para una unidad cartográfica.
///
/// Usa `SIMBOLO_CARTA` (el símbolo impreso en la carta) y, si falta, `SIMBC`.
/// `SIMBC` sigue siendo la clave interna de búsqueda y de metadatos: esta
/// función solo decide el texto visible.
String unitDisplaySymbol(Map<String, Object?> properties) {
  final printed = properties['SIMBOLO_CARTA']?.toString().trim() ?? '';
  if (printed.isNotEmpty) return printed;
  return properties['SIMBC']?.toString().trim() ?? '';
}

/// Identidad interna de una unidad: `OBJECTID` + `SIMBC`.
///
/// Dos polígonos con el mismo símbolo visible pero distinta identidad son
/// unidades distintas (por ejemplo, un símbolo impreso que coincide con el
/// `SIMBC` de un original). Los agregados que suman área por unidad deben
/// usar esta clave, no [unitDisplaySymbol]. El par `LBl` original comparte
/// identidad y se agrupa como antes.
String unitIdentityKey(Map<String, Object?> properties) {
  final objectId = properties['OBJECTID']?.toString().trim() ?? '';
  final symbol = properties['SIMBC']?.toString().trim() ?? '';
  return '$objectId|$symbol';
}

