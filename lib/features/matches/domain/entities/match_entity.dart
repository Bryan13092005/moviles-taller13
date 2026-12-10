/// Entidad pura de dominio que representa un partido de fútbol.
///
/// Independiente de frameworks y del formato JSON de la API.
class MatchEntity {
  const MatchEntity({
    required this.id,
    required this.leagueName,
    required this.countryName,
    required this.homeTeam,
    required this.awayTeam,
    this.homeTeamLogo,
    this.awayTeamLogo,
    this.leagueLogo,
    this.homeScore,
    this.awayScore,
    required this.status,
    this.startTimeUtc,
    bool? hasStartTime,
    this.round,
    this.venue,
  }) : hasStartTime = (hasStartTime ?? true) && startTimeUtc != null;

  /// Identificador único del partido.
  final String id;

  /// Nombre de la liga o competición.
  final String leagueName;

  /// Nombre del país asociado a la liga.
  final String countryName;

  /// Nombre del equipo local.
  final String homeTeam;

  /// Nombre del equipo visitante.
  final String awayTeam;

  /// URL del escudo del equipo local, si está disponible.
  final String? homeTeamLogo;

  /// URL del escudo del equipo visitante, si está disponible.
  final String? awayTeamLogo;

  /// URL del logotipo de la liga o competición, si está disponible.
  final String? leagueLogo;

  /// Goles del equipo local (`null` si aún no hay marcador).
  final int? homeScore;

  /// Goles del equipo visitante (`null` si aún no hay marcador).
  final int? awayScore;

  /// Estado actual del partido reportado por la API (ej. `NS`, `LIVE`, `FT`).
  final String status;

  /// Fecha y hora de inicio del partido en UTC (`null` si la API no la incluye).
  final DateTime? startTimeUtc;

  /// Indica si el partido cuenta con hora de inicio válida (no solo fecha).
  final bool hasStartTime;

  /// Jornada o ronda de la competición, si aplica.
  final String? round;

  /// Nombre del estadio o sede del encuentro, si está disponible.
  final String? venue;

  static const Set<String> _notStartedStatuses = <String>{
    'NS',
    'NOT_STARTED',
    'NOT STARTED',
    'SCHEDULED',
    'INCOMPLETE',
    'TIMED',
    'TBD',
    'UPCOMING',
    'PRE_MATCH',
    'POSTPONED',
    'PST',
    'DELAYED',
    'CANCELED',
    'CANCELLED',
    'CANC',
    'SUSPENDED',
    'ABANDONED',
    'ABD',
  };

  /// Indica si el partido ya comenzó (o finalizó) y cuenta con marcador válido.
  ///
  /// Cuando retorna `false`, la interfaz debe mostrar el indicador `'vs'`.
  bool get hasStarted {
    final normalizedStatus = status.trim().toUpperCase();
    if (normalizedStatus.isNotEmpty &&
        _notStartedStatuses.contains(normalizedStatus)) {
      return false;
    }

    return homeScore != null && awayScore != null;
  }

  /// Indica si debe mostrarse `'vs'` en lugar del marcador numérico.
  bool get shouldShowVs => !hasStarted;

  /// Texto formateado para el marcador (`"2 - 1"`) o `"vs"` si no ha comenzado.
  String get scoreOrVs => hasStarted ? '$homeScore - $awayScore' : 'vs';

  /// Fecha y hora de inicio convertida a la zona horaria local del dispositivo.
  DateTime? get localStartTime => startTimeUtc?.toLocal();

  /// Hora de inicio en formato `HH:mm` en hora local del dispositivo, o `'--:--'`
  /// si la respuesta del servidor no incluye hora válida.
  String get formattedLocalTime {
    if (!hasStartTime) {
      return '--:--';
    }
    final local = localStartTime;
    if (local == null) {
      return '--:--';
    }
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// Fecha de inicio en formato `YYYY-MM-DD` en hora local del dispositivo, o
  /// `'--'` si no existe fecha disponible.
  String get formattedLocalDate {
    final local = localStartTime;
    if (local == null) {
      return '--';
    }
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MatchEntity &&
        other.id == id &&
        other.leagueName == leagueName &&
        other.countryName == countryName &&
        other.homeTeam == homeTeam &&
        other.awayTeam == awayTeam &&
        other.homeTeamLogo == homeTeamLogo &&
        other.awayTeamLogo == awayTeamLogo &&
        other.leagueLogo == leagueLogo &&
        other.homeScore == homeScore &&
        other.awayScore == awayScore &&
        other.status == status &&
        other.startTimeUtc == startTimeUtc &&
        other.hasStartTime == hasStartTime &&
        other.round == round &&
        other.venue == venue;
  }

  @override
  int get hashCode => Object.hash(
    id,
    leagueName,
    countryName,
    homeTeam,
    awayTeam,
    homeTeamLogo,
    awayTeamLogo,
    leagueLogo,
    homeScore,
    awayScore,
    status,
    startTimeUtc,
    hasStartTime,
    round,
    venue,
  );
}
