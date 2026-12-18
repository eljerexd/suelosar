import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/gis/unit_display_symbol.dart';

void main() {
  test('shows the printed SIMBOLO_CARTA when present', () {
    expect(
      unitDisplaySymbol({'SIMBC': 'VIL-000001', 'SIMBOLO_CARTA': 'IWh'}),
      'IWh',
    );
  });

  test('falls back to SIMBC when SIMBOLO_CARTA is missing or empty', () {
    expect(unitDisplaySymbol({'SIMBC': 'AVi3'}), 'AVi3');
    expect(unitDisplaySymbol({'SIMBC': 'AVi3', 'SIMBOLO_CARTA': null}), 'AVi3');
    expect(
      unitDisplaySymbol({'SIMBC': 'AVi3', 'SIMBOLO_CARTA': '   '}),
      'AVi3',
    );
  });

  test('returns an empty string when neither symbol exists', () {
    expect(unitDisplaySymbol(const {}), '');
  });

  test('trims surrounding whitespace from the printed symbol', () {
    expect(
      unitDisplaySymbol({'SIMBC': 'PAT-000001', 'SIMBOLO_CARTA': ' Con. 06p '}),
      'Con. 06p',
    );
  });

  test('identity combines OBJECTID and SIMBC, not the printed symbol', () {
    final villarino = {
      'OBJECTID': '10169',
      'SIMBC': 'VIL-000169',
      'SIMBOLO_CARTA': 'ERi7',
    };
    final original = {'OBJECTID': '865', 'SIMBC': 'ERi7'};
    expect(unitIdentityKey(villarino), '10169|VIL-000169');
    expect(unitIdentityKey(original), '865|ERi7');
    expect(unitIdentityKey(villarino), isNot(unitIdentityKey(original)));
    expect(unitDisplaySymbol(villarino), unitDisplaySymbol(original));
  });

}
