import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';

/// Modelo de datos que extiende [MatchEntity] y mapea la respuesta JSON
/// de la API de Footballdata.io (`GET /matches/date/{date}` y `GET /matches/{match_id}`).
class MatchModel extends MatchEntity {
  const MatchModel({
    required super.id,
    required super.leagueName,
    required super.countryName,
    required super.homeTeam,
    required super.awayTeam,
    super.homeTeamLogo,
    super.awayTeamLogo,
    super.leagueLogo,
    super.homeScore,
    super.awayScore,
    required super.status,
    super.startTimeUtc,
    super.hasStartTime,
    super.round,
    super.venue,
  });

  /// Construye un [MatchModel] desde un objeto JSON de partido.
  ///
  /// Soporta el esquema real de Footballdata.io v1 (`match_id`, `match_date`,
  /// `date_unix`, `home_team.team_name`, `away_team.team_name`,
  /// `league.competition_name`, `league.league_name`, `venue.stadium_name`,
  /// `game_week`, `status_localized`) así como variantes anidadas y planas
  /// (`home.name`, `home_team.name`, `home_team_name`, `home_name`, `kickoff`,
  /// `start_time`, `datetime`, `utc_date`, `date` + `time`, `timestamp`).
  factory MatchModel.fromJson(Map<String, dynamic> json) {
    final leagueMap = _asMap(json['league']) ?? _asMap(json['competition']);
    final countryMap = _asMap(json['country']) ?? _asMap(json['area']);
    final leagueCountryMap = _asMap(leagueMap?['country']);

    final teamsMap = _asMap(json['teams']);
    final homeTeamMap =
        _asMap(json['home_team']) ??
        _asMap(json['homeTeam']) ??
        _asMap(json['home']) ??
        _asMap(teamsMap?['home']) ??
        _asMap(json['local_team']) ??
        _asMap(json['localTeam']);
    final awayTeamMap =
        _asMap(json['away_team']) ??
        _asMap(json['awayTeam']) ??
        _asMap(json['away']) ??
        _asMap(teamsMap?['away']) ??
        _asMap(json['visitor_team']) ??
        _asMap(json['visitorTeam']);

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
      json['match_id'],
      json['id'],
      json['matchId'],
      json['fixture_id'],
    ]) ?? '';

    final leagueName = _firstNonEmptyString(<dynamic>[
      leagueMap?['competition_name'],
      leagueMap?['league_name'],
      leagueMap?['name'],
      leagueMap?['title'],
      json['competition_name'],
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
      homeTeamMap?['team_name'],
      homeTeamMap?['name'],
      homeTeamMap?['full_name'],
      homeTeamMap?['fullName'],
      homeTeamMap?['short_name'],
      homeTeamMap?['shortName'],
      homeTeamMap?['club_name'],
      homeTeamMap?['title'],
      json['home_team_name'],
      json['homeTeamName'],
      json['home_name'],
      json['homeName'],
      json['local_team_name'],
      if (json['home_team'] is String) json['home_team'],
      if (json['homeTeam'] is String) json['homeTeam'],
      if (json['home'] is String) json['home'],
    ]) ?? 'Por definir';

    final awayTeam = _firstNonEmptyString(<dynamic>[
      awayTeamMap?['team_name'],
      awayTeamMap?['name'],
      awayTeamMap?['full_name'],
      awayTeamMap?['fullName'],
      awayTeamMap?['short_name'],
      awayTeamMap?['shortName'],
      awayTeamMap?['club_name'],
      awayTeamMap?['title'],
      json['away_team_name'],
      json['awayTeamName'],
      json['away_name'],
      json['awayName'],
      json['visitor_team_name'],
      if (json['away_team'] is String) json['away_team'],
      if (json['awayTeam'] is String) json['awayTeam'],
      if (json['away'] is String) json['away'],
    ]) ?? 'Por definir';

    final homeTeamLogo = _resolveTeamLogoUrl(
      teamMap: homeTeamMap,
      fallbackCandidates: <dynamic>[
        json['home_team_logo'],
        json['homeTeamLogo'],
        json['home_logo'],
        json['homeLogo'],
      ],
    );

    final awayTeamLogo = _resolveTeamLogoUrl(
      teamMap: awayTeamMap,
      fallbackCandidates: <dynamic>[
        json['away_team_logo'],
        json['awayTeamLogo'],
        json['away_logo'],
        json['awayLogo'],
      ],
    );

    final leagueLogo = _firstValidImageUrl(<dynamic>[
      leagueMap?['image'],
      leagueMap?['league_image'],
      leagueMap?['logo'],
      leagueMap?['emblem'],
      json['league_image'],
      json['league_logo'],
      json['leagueLogo'],
    ]);

    final status = _extractStatus(json);

    final roundMap = _asMap(json['round']);
    final rawGameWeek = _parseInt(json['game_week'] ?? json['gameWeek']);
    final round = _firstNonEmptyString(<dynamic>[
      roundMap?['name'],
      if (json['round'] is! Map) json['round'],
      json['matchday'],
      json['stage'],
      if (rawGameWeek != null && rawGameWeek > 0) 'Jornada $rawGameWeek',
    ]);

    final venueMap = _asMap(json['venue']) ?? _asMap(json['stadium']);
    final venue = _firstNonEmptyString(<dynamic>[
      venueMap?['name'],
      venueMap?['stadium_name'],
      venueMap?['stadiumName'],
      if (json['venue'] is String) json['venue'],
      json['venue_name'],
      json['venueName'],
      if (json['stadium'] is String) json['stadium'],
      json['stadium_name'],
    ]);

    final parsedTime = _parseStartTimeUtc(json);

    return MatchModel(
      id: id,
      leagueName: leagueName,
      countryName: countryName,
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      homeTeamLogo: homeTeamLogo,
      awayTeamLogo: awayTeamLogo,
      leagueLogo: leagueLogo,
      homeScore: parsedScores.home,
      awayScore: parsedScores.away,
      status: status,
      startTimeUtc: parsedTime.startTimeUtc,
      hasStartTime: parsedTime.hasStartTime,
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
      'home_team_logo': homeTeamLogo,
      'away_team_logo': awayTeamLogo,
      'league_logo': leagueLogo,
      'home_score': homeScore,
      'away_score': awayScore,
      'status': status,
      'start_time_utc': startTimeUtc?.toUtc().toIso8601String(),
      'round': round,
      'venue': venue,
    };
  }

  static String _extractStatus(Map<String, dynamic> json) {
    final statusMap = _asMap(json['status']);
    final rawStatus = _firstNonEmptyString(<dynamic>[
      statusMap?['short'],
      statusMap?['code'],
      statusMap?['long'],
      statusMap?['name'],
      if (json['status'] is String) json['status'],
      json['status_short'],
    ]);
    final localizedStatus = _firstNonEmptyString(<dynamic>[
      json['status_localized'],
      json['statusLocalized'],
    ]);

    if (rawStatus != null) {
      final lower = rawStatus.toLowerCase();
      if ((lower == 'incomplete' || lower == 'complete') &&
          localizedStatus != null) {
        return localizedStatus;
      }
      return rawStatus;
    }

    return localizedStatus ?? 'NS';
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
      if (candidate == null || candidate is Map || candidate is List) continue;
      final value = candidate.toString().trim();
      if (value.isNotEmpty && value.toLowerCase() != 'null') {
        return value;
      }
    }
    return null;
  }

  static String? _resolveTeamLogoUrl({
    required Map<String, dynamic>? teamMap,
    required List<dynamic> fallbackCandidates,
  }) {
    final rawUrl = _firstValidImageUrl(<dynamic>[
      teamMap?['team_logo'],
      teamMap?['logo'],
      teamMap?['crest'],
      teamMap?['image'],
      teamMap?['badge'],
      ...fallbackCandidates,
    ]);
    if (rawUrl == null) {
      return null;
    }

    return _normalizeFootballDataTeamLogoUrl(
      rawUrl: rawUrl,
      seoSlug: _firstNonEmptyString(<dynamic>[teamMap?['seo_slug']]),
      country: _firstNonEmptyString(<dynamic>[teamMap?['country']]),
    );
  }

  /// Corrige un bug conocido del endpoint `GET /matches/{match_id}` de
  /// Footballdata.io v1, donde `team_logo` antepone el país al nombre del
  /// archivo (p. ej. `france-olympique-de-marseille.png`, que devuelve HTTP 404)
  /// mientras el recurso real se sirve en `/img/team/{seo_slug}.png` (HTTP 200).
  static String _normalizeFootballDataTeamLogoUrl({
    required String rawUrl,
    String? seoSlug,
    String? country,
  }) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null ||
        !uri.host.toLowerCase().endsWith('footballdata.io') ||
        !uri.path.startsWith('/img/team/')) {
      return rawUrl;
    }

    final fileName = uri.path.substring('/img/team/'.length);
    if (fileName.isEmpty) {
      return rawUrl;
    }

    final dotIndex = fileName.lastIndexOf('.');
    final extension = dotIndex > 0 ? fileName.substring(dotIndex) : '.png';

    final normalizedSlug = seoSlug?.trim().toLowerCase();
    if (normalizedSlug != null &&
        normalizedSlug.isNotEmpty &&
        fileName.toLowerCase().endsWith('-$normalizedSlug$extension')) {
      return uri
          .replace(path: '/img/team/$normalizedSlug$extension')
          .toString();
    }

    final normalizedCountry = country
        ?.trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (normalizedCountry != null &&
        normalizedCountry.isNotEmpty &&
        fileName.toLowerCase().startsWith('$normalizedCountry-')) {
      final strippedFileName = fileName.substring(normalizedCountry.length + 1);
      if (strippedFileName.isNotEmpty) {
        return uri.replace(path: '/img/team/$strippedFileName').toString();
      }
    }

    return rawUrl;
  }

  static String? _firstValidImageUrl(List<dynamic> candidates) {
    for (final candidate in candidates) {
      if (candidate == null || candidate is Map || candidate is List) continue;
      final value = candidate.toString().trim();
      if (value.isEmpty || value.toLowerCase() == 'null') continue;
      final uri = Uri.tryParse(value);
      if (uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.isNotEmpty) {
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

  /// Parsea la fecha/hora de inicio buscando en orden las claves reales de
  /// Footballdata.io (`kickoff`, `start_time`, `match_date`, `datetime`,
  /// `utc_date`, `date` + `time`, y timestamps Unix `date_unix`/`timestamp`).
  ///
  /// Nunca usa `DateTime.now()` como fallback: si no existe hora válida,
  /// retorna `hasStartTime: false` para que la UI muestre `--:--`.
  static ({DateTime? startTimeUtc, bool hasStartTime}) _parseStartTimeUtc(
    Map<String, dynamic> json,
  ) {
    final startingAtMap = _asMap(json['starting_at']);
    final timeMap = _asMap(json['time']);

    final directCandidates = <dynamic>[
      json['kickoff'],
      json['kickoff_utc'],
      json['start_time'],
      json['start_time_utc'],
      json['startTime'],
      json['startTimeUtc'],
      json['match_date'],
      json['matchDate'],
      json['match_datetime'],
      json['datetime'],
      json['date_time'],
      json['utc_date'],
      json['utcDate'],
      json['date_utc'],
      json['dateUtc'],
      json['starting_at'],
      json['startingAt'],
      startingAtMap?['date_time'],
      timeMap?['starting_at'],
    ];

    String? dateOnlyCandidate;

    for (final candidate in directCandidates) {
      if (candidate == null || candidate is Map || candidate is List) continue;

      if (candidate is num) {
        final parsedUnix = _parseUnixTimestamp(candidate);
        if (parsedUnix != null) {
          return (startTimeUtc: parsedUnix, hasStartTime: true);
        }
        continue;
      }

      final raw = candidate.toString().trim();
      if (raw.isEmpty || raw.toLowerCase() == 'null') continue;

      if (_isPureInteger(raw)) {
        final parsedUnix = _parseUnixTimestamp(raw);
        if (parsedUnix != null) {
          return (startTimeUtc: parsedUnix, hasStartTime: true);
        }
        continue;
      }

      if (_hasTimeComponent(raw)) {
        final parsed = _parseIsoAsUtc(raw);
        if (parsed != null) {
          return (startTimeUtc: parsed, hasStartTime: true);
        }
      } else {
        dateOnlyCandidate ??= raw;
      }
    }

    final rawDate = _firstNonEmptyString(<dynamic>[
      json['date'],
      json['match_day'],
      startingAtMap?['date'],
    ]);
    final rawTime = _firstNonEmptyString(<dynamic>[
      json['time'],
      json['kickoff_time'],
      startingAtMap?['time'],
    ]);

    if (rawDate != null) {
      if (_hasTimeComponent(rawDate)) {
        final parsed = _parseIsoAsUtc(rawDate);
        if (parsed != null) {
          return (startTimeUtc: parsed, hasStartTime: true);
        }
      } else if (rawTime != null && _looksLikeClockTime(rawTime)) {
        final normalizedTime = _normalizeClockTime(rawTime);
        final parsed = _parseIsoAsUtc('${rawDate}T$normalizedTime');
        if (parsed != null) {
          return (startTimeUtc: parsed, hasStartTime: true);
        }
      } else {
        dateOnlyCandidate ??= rawDate;
      }
    }

    final unixCandidates = <dynamic>[
      json['date_unix'],
      json['timestamp'],
      json['start_timestamp'],
      json['kickoff_timestamp'],
      json['match_timestamp'],
      json['unix_timestamp'],
      startingAtMap?['timestamp'],
      timeMap?['timestamp'],
    ];

    for (final rawUnix in unixCandidates) {
      final parsedUnix = _parseUnixTimestamp(rawUnix);
      if (parsedUnix != null) {
        return (startTimeUtc: parsedUnix, hasStartTime: true);
      }
    }

    if (dateOnlyCandidate != null) {
      final parsedDateOnly = _parseIsoAsUtc('${dateOnlyCandidate}T00:00:00Z');
      if (parsedDateOnly != null) {
        return (startTimeUtc: parsedDateOnly, hasStartTime: false);
      }
    }

    return (startTimeUtc: null, hasStartTime: false);
  }

  static bool _hasTimeComponent(String raw) {
    return (raw.contains('T') || raw.contains(' ')) && raw.contains(':');
  }

  static bool _looksLikeClockTime(String raw) {
    return RegExp(r'^\d{1,2}:\d{2}(:\d{2})?(Z|[+-]\d{2}:?\d{2})?$')
        .hasMatch(raw.trim());
  }

  static String _normalizeClockTime(String raw) {
    final trimmed = raw.trim();
    if (RegExp(r'^\d{1,2}:\d{2}$').hasMatch(trimmed)) {
      final parts = trimmed.split(':');
      return '${parts[0].padLeft(2, '0')}:${parts[1]}:00';
    }
    return trimmed;
  }

  static bool _isPureInteger(String raw) {
    return RegExp(r'^-?\d+$').hasMatch(raw.trim());
  }

  static DateTime? _parseUnixTimestamp(dynamic raw) {
    final value = _parseInt(raw);
    if (value == null || value <= 0) {
      return null;
    }
    final isMilliseconds = value.abs() >= 1000000000000;
    return DateTime.fromMillisecondsSinceEpoch(
      isMilliseconds ? value : value * 1000,
      isUtc: true,
    );
  }

  /// Parsea una fecha/hora ISO-8601 garantizando interpretación UTC cuando la
  /// cadena no especifica sufijo de zona horaria (`Z` o `±HH:MM`).
  static DateTime? _parseIsoAsUtc(String raw) {
    final normalized = raw.trim().replaceFirst(' ', 'T');
    final hasTimeZone = RegExp(
      r'(Z|[+-]\d{2}:?\d{2})$',
      caseSensitive: false,
    ).hasMatch(normalized);
    final candidate = hasTimeZone ? normalized : '${normalized}Z';
    return DateTime.tryParse(candidate)?.toUtc();
  }
}
