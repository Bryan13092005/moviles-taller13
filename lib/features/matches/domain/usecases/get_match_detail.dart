import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/repositories/matches_repository.dart';

/// Caso de uso para obtener el detalle completo de un partido específico.
class GetMatchDetail {
  const GetMatchDetail(this._repository);

  final MatchesRepository _repository;

  /// Ejecuta la consulta del partido identificado por [matchId].
  Future<MatchEntity> call(String matchId) {
    return _repository.getMatchDetail(matchId);
  }
}
