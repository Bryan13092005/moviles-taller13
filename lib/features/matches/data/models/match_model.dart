import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';

/// Modelo de datos que extiende [MatchEntity] y mapea la respuesta JSON
/// de la API de Footballdata.io (`GET /matches/date/{date}`).
class MatchModel extends MatchEntity {
  const MatchModel({
    required super.id,
    required super.leagueName,
    required super.countryName,
    required super.homeTeam,
    required super.awayTeam,
    super.homeScore,
    super.awayScore,
    required super.status,
    required super.startTimeUtc,
    super.round,
    super.venue,
  });

  /// Construye un [MatchModel] desde un objeto JSON de partido.
  ///
  /// Soporta estructuras planas y anidadas habituales de Footballdata.io
  /// (por ejemplo `home_team.name`, `scores.home_score`, `league.name`,
  /// `date` + `time` o timestamps ISO-8601/Unix).
  factory MatchModel.fromJson(Map<String, dynamic> json) {
    final leagueMap = _asMap(json['league']) ?? _asMap(json['competition']);
    final countryMap = _asMap(json['country']) ?? _asMap(json['area']);
    final leagueCountryMap = _asMap(leagueMap?['country']);

    final homeTeamMap =
        _asMap(json['home_team']) ??
        _asMap(json['homeTeam']) ??
        _asMap(_asMap(json['teams'])?['home']);
    final awayTeamMap =
        _asMap(json['away_team']) ??
        _asMap(json['awayTeam']) ??
        _asMap(_asMap(json['teams'])?['away']);

    final scoresMap =
        _asMap(json['scores']) ??
        _asMap(json['score']) ??
        _asMap(json['goals']) ??
        _asMap(json['result']);
    final fullTimeScoreMap =
        _asMap(scoresMap?['fullTime']) ?? _asMap(scoresMap?['fulltime']);

    final parsedScores = _extractScores(
      json: json,
      scoresMap: scoresMap,
      fullTimeScoreMap: fullTimeScoreMap,
    );

    final id = _firstNonEmptyString(<dynamic>[
      json['id'],
      json['match_id'],
      json['matchId'],
      json['fixture_id'],
    ]) ?? '';

    final leagueName = _firstNonEmptyString(<dynamic>[
      leagueMap?['name'],
      leagueMap?['league_name'],
      json['league_name'],
      json['leagueName'],
      if (json['league'] is String) json['league'],
      if (json['competition'] is String) json['competition'],
    ]) ?? 'Liga sin especificar';

    final countryName = _firstNonEmptyString(<dynamic>[
      countryMap?['name'],
      leagueCountryMap?['name'],
      if (leagueMap?['country'] is String) leagueMap?['country'],
      leagueMap?['country_name'],
      json['country_name'],
      json['countryName'],
      if (json['country'] is String) json['country'],
    ]) ?? '';

    final homeTeam = _firstNonEmptyString(<dynamic>[
      homeTeamMap?['name'],
      homeTeamMap?['short_name'],
      homeTeamMap?['shortName'],
      json['home_team_name'],
      json['homeTeamName'],
      if (json['home_team'] is String) json['home_team'],
      if (json['homeTeam'] is String) json['homeTeam'],
    ]) ?? 'Equipo local';

    final awayTeam = _firstNonEmptyString(<dynamic>[
      awayTeamMap?['name'],
      awayTeamMap?['short_name'],
      awayTeamMap?['shortName'],
      json['away_team_name'],
      json['awayTeamName'],
      if (json['away_team'] is String) json['away_team'],
      if (json['awayTeam'] is String) json['awayTeam'],
    ]) ?? 'Equipo visitante';

    final statusMap = _asMap(json['status']);
    final status = _firstNonEmptyString(<dynamic>[
      statusMap?['short'],
      statusMap?['code'],
      statusMap?['long'],
      statusMap?['name'],
      if (json['status'] is String) json['status'],
      json['status_short'],
    ]) ?? 'NS';

    final roundMap = _asMap(json['round']);
    final round = _firstNonEmptyString(<dynamic>[
      roundMap?['name'],
      if (json['round'] is! Map) json['round'],
      json['matchday'],
      json['stage'],
    ]);

    final venueMap = _asMap(json['venue']) ?? _asMap(json['stadium']);
    final venue = _firstNonEmptyString(<dynamic>[
      venueMap?['name'],
      if (json['venue'] is String) json['venue'],
      json['venue_name'],
      json['venueName'],
      if (json['stadium'] is String) json['stadium'],
      json['stadium_name'],
    ]);

    final startTimeUtc = _parseStartTimeUtc(json);

    return MatchModel(
      id: id,
      leagueName: leagueName,
      countryName: countryName,
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      homeScore: parsedScores.home,
      awayScore: parsedScores.away,
      status: status,
      startTimeUtc: startTimeUtc,
      round: round,
      venue: venue,
    );
  }

  /// Serializa el modelo a JSON en formato plano estandarizado.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'league_name': leagueName,
      'country_name': countryName,
      'home_team': homeTeam,
      'away_team': awayTeam,
      'home_score': homeScore,
      'away_score': awayScore,
      'status': status,
      'start_time_utc': startTimeUtc.toUtc().toIso8601String(),
      'round': round,
      'venue': venue,
    };
  }

  static Map<String, dynamic>? _asMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map(
        (dynamic key, dynamic val) => MapEntry<String, dynamic>(
          key.toString(),
          val,
        ),
      );
    }
    return null;
  }

  static String? _firstNonEmptyString(List<dynamic> candidates) {
    for (final candidate in candidates) {
      if (candidate == null) continue;
      final value = candidate.toString().trim();
      if (value.isNotEmpty && value.toLowerCase() != 'null') {
        return value;
      }
    }
    return null;
  }

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      return int.tryParse(trimmed);
    }
    return null;
  }

  static ({int? home, int? away}) _extractScores({
    required Map<String, dynamic> json,
    required Map<String, dynamic>? scoresMap,
    required Map<String, dynamic>? fullTimeScoreMap,
  }) {
    final home =
        _parseInt(json['home_score']) ??
        _parseInt(json['homeScore']) ??
        _parseInt(scoresMap?['home_score']) ??
        _parseInt(scoresMap?['homeScore']) ??
        _parseInt(scoresMap?['home']) ??
        _parseInt(scoresMap?['goalsHomeTeam']) ??
        _parseInt(fullTimeScoreMap?['home']) ??
        _parseInt(fullTimeScoreMap?['home_score']);

    final away =
        _parseInt(json['away_score']) ??
        _parseInt(json['awayScore']) ??
        _parseInt(scoresMap?['away_score']) ??
        _parseInt(scoresMap?['awayScore']) ??
        _parseInt(scoresMap?['away']) ??
        _parseInt(scoresMap?['goalsAwayTeam']) ??
        _parseInt(fullTimeScoreMap?['away']) ??
        _parseInt(fullTimeScoreMap?['away_score']);

    if (home != null && away != null) {
      return (home: home, away: away);
    }

    final scoreString = _firstNonEmptyString(<dynamic>[
      scoresMap?['ft_score'],
      scoresMap?['current'],
      if (json['score'] is String) json['score'],
    ]);

    if (scoreString != null && scoreString.contains('-')) {
      final parts = scoreString.split('-');
      if (parts.length == 2) {
        final parsedHome = int.tryParse(parts[0].trim());
        final parsedAway = int.tryParse(parts[1].trim());
        if (parsedHome != null && parsedAway != null) {
          return (home: parsedHome, away: parsedAway);
        }
      }
    }

    return (home: home, away: away);
  }

  static DateTime _parseStartTimeUtc(Map<String, dynamic> json) {
    final directIso = _firstNonEmptyString(<dynamic>[
      json['start_time_utc'],
      json['startTimeUtc'],
      json['utc_date'],
      json['utcDate'],
      json['kickoff_utc'],
      json['kickoff'],
      json['datetime'],
      json['starting_at'],
    ]);

    if (directIso != null) {
      final parsed = _parseIsoAsUtc(directIso);
      if (parsed != null) return parsed;
    }

    final rawDate = _firstNonEmptyString(<dynamic>[json['date']]);
    final rawTime = _firstNonEmptyString(<dynamic>[json['time']]);

    if (rawDate != null) {
      if (rawDate.contains('T') || rawDate.contains(' ')) {
        final parsed = _parseIsoAsUtc(rawDate);
        if (parsed != null) return parsed;
      } else if (rawTime != null) {
        final normalizedTime = rawTime.length == 5 ? '$rawTime:00' : rawTime;
        final parsed = _parseIsoAsUtc('${rawDate}T$normalizedTime');
        if (parsed != null) return parsed;
      } else {
        final parsed = _parseIsoAsUtc('${rawDate}T00:00:00Z');
        if (parsed != null) return parsed;
      }
    }

    final rawTimestamp = _parseInt(json['timestamp']);
    if (rawTimestamp != null) {
      final isMilliseconds = rawTimestamp.abs() >= 1000000000000;
      return DateTime.fromMillisecondsSinceEpoch(
        isMilliseconds ? rawTimestamp : rawTimestamp * 1000,
        isUtc: true,
      );
    }

    return DateTime.now().toUtc();
  }

  /// Parsea una fecha/hora ISO-8601 garantizando interpretación UTC cuando la
  /// cadena no especifica sufijo de zona horaria (`Z` o `±HH:MM`).
  static DateTime? _parseIsoAsUtc(String raw) {
    final normalized = raw.trim().replaceFirst(' ', 'T');
    final hasTimeZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false)
        .hasMatch(normalized);
    final candidate = hasTimeZone ? normalized : '${normalized}Z';
    return DateTime.tryParse(candidate)?.toUtc();
  }
}
