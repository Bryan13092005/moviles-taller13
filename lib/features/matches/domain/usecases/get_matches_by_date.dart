import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/repositories/matches_repository.dart';

/// Caso de uso para obtener los partidos programados en una fecha específica.
class GetMatchesByDate {
  const GetMatchesByDate(this._repository);

  final MatchesRepository _repository;

  /// Ejecuta la consulta de partidos para la [date] proporcionada.
  Future<List<MatchEntity>> call(DateTime date) {
    return _repository.getMatchesByDate(date);
  }
}
