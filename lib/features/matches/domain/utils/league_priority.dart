/// Utilidad de dominio para priorizar competiciones y ligas principales
/// al consultar múltiples ligas y al ordenar las secciones en pantalla.
class LeaguePriority {
  const LeaguePriority._();

  /// Retorna un índice numérico de prioridad (menor valor = mayor importancia).
  ///
  /// Las competiciones top europeas e internacionales aparecen primero; las
  /// demás competiciones reciben la prioridad por defecto (`100`).
  static int rank({
    required String leagueName,
    String countryName = '',
  }) {
    final normalizedLeague = _normalize(leagueName);
    final normalizedCountry = _normalize(countryName);

    if (normalizedLeague.isEmpty) {
      return 999;
    }

    // 1. UEFA Champions League
    if (normalizedLeague.contains('champions league') &&
        !normalizedLeague.contains('women') &&
        !normalizedLeague.contains('youth') &&
        !normalizedLeague.contains('afc') &&
        !normalizedLeague.contains('caf') &&
        !normalizedLeague.contains('concacaf')) {
      return 0;
    }

    // 2. Premier League (England)
    if (_isExactOrContains(normalizedLeague, 'premier league') &&
        (normalizedCountry.isEmpty ||
            normalizedCountry.contains('england') ||
            normalizedCountry.contains('uk') ||
            normalizedLeague.contains('england'))) {
      return 1;
    }

    // 3. La Liga (Spain)
    if ((normalizedLeague.contains('la liga') ||
            normalizedLeague.contains('laliga') ||
            normalizedLeague.contains('primera division')) &&
        !normalizedLeague.contains('2') &&
        !normalizedLeague.contains('segunda') &&
        (normalizedCountry.isEmpty ||
            normalizedCountry.contains('spain') ||
            normalizedCountry.contains('espana') ||
            normalizedLeague.contains('spain'))) {
      return 2;
    }

    // 4. Serie A (Italy)
    if (normalizedLeague.contains('serie a') &&
        (normalizedCountry.isEmpty ||
            normalizedCountry.contains('italy') ||
            normalizedCountry.contains('italia') ||
            normalizedLeague.contains('italy'))) {
      return 3;
    }

    // 5. Bundesliga (Germany)
    if (normalizedLeague.contains('bundesliga') &&
        !normalizedLeague.contains('2.') &&
        !normalizedLeague.contains('2 bundesliga') &&
        (normalizedCountry.isEmpty ||
            normalizedCountry.contains('germany') ||
            normalizedCountry.contains('alemania') ||
            normalizedLeague.contains('germany'))) {
      return 4;
    }

    // 6. UEFA Europa League
    if (normalizedLeague.contains('europa league')) {
      return 5;
    }

    // 7. Ligue 1 (France)
    if (normalizedLeague.contains('ligue 1') &&
        (normalizedCountry.isEmpty ||
            normalizedCountry.contains('france') ||
            normalizedCountry.contains('francia') ||
            normalizedLeague.contains('france'))) {
      return 6;
    }

    // 8. World Cup
    if (normalizedLeague.contains('world cup') ||
        normalizedLeague.contains('copa del mundo') ||
        normalizedLeague.contains('mundial')) {
      return 7;
    }

    // 9. UEFA Conference League
    if (normalizedLeague.contains('conference league')) {
      return 8;
    }

    // 10. Copa Libertadores / Copa América / Euro
    if (normalizedLeague.contains('libertadores')) {
      return 9;
    }
    if (normalizedLeague.contains('copa america') ||
        normalizedLeague.contains('european championship') ||
        normalizedLeague == 'euro' ||
        normalizedLeague.contains('uefa euro')) {
      return 10;
    }

    // 11. Otras ligas destacadas
    if (normalizedLeague.contains('eredivisie') ||
        normalizedLeague.contains('primeira liga') ||
        normalizedLeague.contains('brasileirao') ||
        normalizedLeague.contains('mls') ||
        normalizedLeague.contains('major league soccer') ||
        normalizedLeague.contains('liga mx') ||
        normalizedLeague.contains('betplay')) {
      return 15;
    }

    return 100;
  }

  /// Compara dos ligas por prioridad y, en empate, alfabéticamente.
  static int compare({
    required String leagueA,
    String countryA = '',
    required String leagueB,
    String countryB = '',
  }) {
    final rankA = rank(leagueName: leagueA, countryName: countryA);
    final rankB = rank(leagueName: leagueB, countryName: countryB);
    if (rankA != rankB) {
      return rankA.compareTo(rankB);
    }
    return leagueA.toLowerCase().compareTo(leagueB.toLowerCase());
  }

  /// Normaliza nombres para comparación consistente (minúsculas y sin tildes básicas).
  static String normalizeName(String value) => _normalize(value);

  static bool _isExactOrContains(String normalized, String token) {
    return normalized == token || normalized.contains(token);
  }

  static String _normalize(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ñ', 'n');
  }
}
