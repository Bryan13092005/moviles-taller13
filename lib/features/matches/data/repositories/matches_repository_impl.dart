import 'package:flutter/foundation.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/features/matches/data/datasources/matches_remote_datasource.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/repositories/matches_repository.dart';

/// Implementación de [MatchesRepository] que coordina el acceso al datasource
/// remoto y garantiza la propagación de excepciones tipadas ([AppException]).
class MatchesRepositoryImpl implements MatchesRepository {
  const MatchesRepositoryImpl(this._remoteDatasource);

  final MatchesRemoteDatasource _remoteDatasource;

  @override
  Future<List<MatchEntity>> getMatchesByDate(DateTime date) async {
    try {
      return await _remoteDatasource.getMatchesByDate(date);
    } on AppException {
      rethrow;
    } catch (error) {
      debugPrint(
        '[MatchesRepositoryImpl] Error inesperado en getMatchesByDate: $error',
      );
      throw ServerException(
        userMessage:
            'Ocurrió un error inesperado al cargar los partidos. Intenta nuevamente.',
        technicalDetail: 'MatchesRepositoryImpl.getMatchesByDate: $error',
      );
    }
  }

  @override
  Future<MatchEntity> getMatchDetail(String matchId) async {
    try {
      return await _remoteDatasource.getMatchDetail(matchId);
    } on AppException {
      rethrow;
    } catch (error) {
      debugPrint(
        '[MatchesRepositoryImpl] Error inesperado en getMatchDetail($matchId): $error',
      );
      throw ServerException(
        userMessage:
            'Ocurrió un error inesperado al cargar el detalle del partido. Intenta nuevamente.',
        technicalDetail: 'MatchesRepositoryImpl.getMatchDetail: $error',
      );
    }
  }
}
