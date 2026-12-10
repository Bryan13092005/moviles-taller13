import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';

/// Contrato abstracto del repositorio de partidos en la capa de dominio.
abstract class MatchesRepository {
  /// Obtiene el listado de partidos programados para la [date] indicada.
  Future<List<MatchEntity>> getMatchesByDate(DateTime date);
}
