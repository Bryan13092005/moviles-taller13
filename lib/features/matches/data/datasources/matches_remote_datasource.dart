import 'package:flutter/foundation.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/core/network/dio_client.dart';
import 'package:football_matches_app/features/matches/data/models/match_model.dart';

/// Contrato de la fuente de datos remota para consultar partidos desde la API.
abstract class MatchesRemoteDatasource {
  /// Consulta `GET /matches/date/{date}` formateando [date] como `YYYY-MM-DD`.
  Future<List<MatchModel>> getMatchesByDate(DateTime date);

  /// Consulta `GET /matches/{match_id}` para obtener el detalle de un partido.
  Future<MatchModel> getMatchDetail(String matchId);
}

/// Implementación de [MatchesRemoteDatasource] respaldada por [DioClient].
class MatchesRemoteDatasourceImpl implements MatchesRemoteDatasource {
  const MatchesRemoteDatasourceImpl(this._dioClient);

  final DioClient _dioClient;

  /// Formatea una fecha como `YYYY-MM-DD` según el contrato de Footballdata.io.
  static String formatApiDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  @override
  Future<List<MatchModel>> getMatchesByDate(DateTime date) async {
    final formattedDate = formatApiDate(date);
    final path = '/matches/date/$formattedDate';

    final response = await _dioClient.get<dynamic>(path);
    final payload = response.data;

    try {
      final rawItems = _extractMatchList(payload);
      return rawItems
          .map(
            (Map<String, dynamic> item) => MatchModel.fromJson(item),
          )
          .toList(growable: false);
    } on AppException {
      rethrow;
    } catch (error) {
      debugPrint(
        '[MatchesRemoteDatasource] Error parseando respuesta de $path: $error',
      );
      throw ServerException(
        statusCode: response.statusCode,
        userMessage:
            'No se pudieron interpretar los datos recibidos del servidor.',
        technicalDetail: 'Error de parseo en $path: $error',
      );
    }
  }

  @override
  Future<MatchModel> getMatchDetail(String matchId) async {
    final sanitizedId = matchId.trim();
    if (sanitizedId.isEmpty) {
      throw const ServerException(
        statusCode: 400,
        userMessage: 'No se pudo identificar el partido seleccionado.',
        technicalDetail: 'getMatchDetail invocado con matchId vacío.',
      );
    }

    final path = '/matches/${Uri.encodeComponent(sanitizedId)}';
    final response = await _dioClient.get<dynamic>(path);
    final payload = response.data;

    try {
      final rawMatch = _extractMatchObject(payload);
      return MatchModel.fromJson(rawMatch);
    } on AppException {
      rethrow;
    } catch (error) {
      debugPrint(
        '[MatchesRemoteDatasource] Error parseando respuesta de $path: $error',
      );
      throw ServerException(
        statusCode: response.statusCode,
        userMessage:
            'No se pudieron interpretar los datos recibidos del servidor.',
        technicalDetail: 'Error de parseo en $path: $error',
      );
    }
  }

  /// Extrae la lista de partidos desde `{"success": true, "data": ...}`,
  /// soportando tanto una lista directa en `data` como un objeto paginado o
  /// envuelto (`data.data`, `data.matches`, `data.fixtures`).
  static List<Map<String, dynamic>> _extractMatchList(dynamic payload) {
    if (payload == null) {
      return const <Map<String, dynamic>>[];
    }

    if (payload is List) {
      return _normalizeMapList(payload);
    }

    if (payload is Map) {
      final dataNode = payload['data'];
      if (dataNode == null) {
        return const <Map<String, dynamic>>[];
      }

      if (dataNode is List) {
        return _normalizeMapList(dataNode);
      }

      if (dataNode is Map) {
        final nestedList =
            dataNode['data'] ??
            dataNode['matches'] ??
            dataNode['fixtures'] ??
            dataNode['items'];

        if (nestedList == null) {
          if (dataNode.isEmpty) {
            return const <Map<String, dynamic>>[];
          }
          throw const FormatException(
            'El nodo "data" no contiene una lista reconocible de partidos.',
          );
        }

        if (nestedList is List) {
          return _normalizeMapList(nestedList);
        }
      }
    }

    throw FormatException(
      'Formato inesperado en la respuesta del servidor: ${payload.runtimeType}',
    );
  }

  /// Extrae un objeto de partido desde `{"success": true, "data": {...}}`,
  /// soportando envolturas anidadas (`data.match`, `data.fixture`, `data.data`)
  /// o una lista con un único elemento.
  static Map<String, dynamic> _extractMatchObject(dynamic payload) {
    if (payload is Map) {
      final normalizedPayload = _normalizeMap(payload);
      if (normalizedPayload.containsKey('data')) {
        final dataNode = normalizedPayload['data'];
        if (dataNode is Map) {
          final normalizedData = _normalizeMap(dataNode);
          if (normalizedData.isEmpty) {
            throw const FormatException(
              'El nodo "data" no contiene información del partido.',
            );
          }

          final hasDirectMatchFields =
              normalizedData.containsKey('home_team') ||
              normalizedData.containsKey('homeTeam') ||
              normalizedData.containsKey('teams') ||
              normalizedData.containsKey('id') ||
              normalizedData.containsKey('match_id');

          if (!hasDirectMatchFields) {
            final nested =
                normalizedData['match'] ??
                normalizedData['fixture'] ??
                normalizedData['data'];
            if (nested is Map && nested.isNotEmpty) {
              return _normalizeMap(nested);
            }
          }

          return normalizedData;
        }

        if (dataNode is List) {
          final items = _normalizeMapList(dataNode);
          if (items.isNotEmpty) {
            return items.first;
          }
          throw const FormatException(
            'El nodo "data" está vacío para el partido consultado.',
          );
        }

        throw FormatException(
          'El nodo "data" no contiene un objeto de partido válido: ${dataNode.runtimeType}',
        );
      }

      if (normalizedPayload.isNotEmpty) {
        return normalizedPayload;
      }
    }

    throw FormatException(
      'Formato inesperado en la respuesta del servidor: ${payload.runtimeType}',
    );
  }

  static Map<String, dynamic> _normalizeMap(Map<dynamic, dynamic> map) {
    if (map is Map<String, dynamic>) {
      return map;
    }
    return map.map(
      (dynamic key, dynamic value) => MapEntry<String, dynamic>(
        key.toString(),
        value,
      ),
    );
  }

  static List<Map<String, dynamic>> _normalizeMapList(List<dynamic> list) {
    final result = <Map<String, dynamic>>[];
    for (final item in list) {
      if (item is Map) {
        result.add(_normalizeMap(item));
      }
    }
    return result;
  }
}
