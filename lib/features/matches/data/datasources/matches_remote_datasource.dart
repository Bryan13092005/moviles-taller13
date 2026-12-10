import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/core/network/dio_client.dart';
import 'package:football_matches_app/features/matches/data/models/match_model.dart';
import 'package:football_matches_app/features/matches/domain/utils/league_priority.dart';

/// Contrato de la fuente de datos remota para consultar partidos desde la API.
abstract class MatchesRemoteDatasource {
  /// Consulta `GET /matches/date/{date}` formateando [date] como `YYYY-MM-DD`.
  Future<List<MatchModel>> getMatchesByDate(DateTime date);

  /// Consulta `GET /matches/{match_id}` para obtener el detalle de un partido.
  Future<MatchModel> getMatchDetail(String matchId);
}

/// Implementación de [MatchesRemoteDatasource] respaldada por [DioClient].
class MatchesRemoteDatasourceImpl implements MatchesRemoteDatasource {
  MatchesRemoteDatasourceImpl(this._dioClient);

  static const int _pageLimit = 100;
  static const int _maxPagesToFetch = 3;
  static const int _minDistinctLeagues = 3;
  static const int _maxFallbackLeagueQueries = 4;

  final DioClient _dioClient;
  List<_LeagueSummary>? _cachedLeagues;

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

    final response = await _dioClient.get<dynamic>(
      path,
      queryParameters: const <String, dynamic>{
        'limit': _pageLimit,
        'page': 1,
      },
    );
    final payload = response.data;

    final matchesById = <String, MatchModel>{};
    final presentLeagueIds = <String>{};
    final presentLeagueNames = <String>{};

    try {
      final rawItems = _extractMatchList(payload);
      if (rawItems.isNotEmpty) {
        debugPrint(
          '[MatchesRemoteDatasource] Primer JSON crudo de $path: '
          '${jsonEncode(rawItems.first)}',
        );
      }

      _addParsedMatches(
        rawItems: rawItems,
        matchesById: matchesById,
        presentLeagueIds: presentLeagueIds,
        presentLeagueNames: presentLeagueNames,
      );

      // Si el servidor indica más páginas, consulta las páginas restantes (hasta el tope seguro).
      final totalPages = _extractTotalPages(payload);
      if (totalPages > 1) {
        final maxPage =
            totalPages < _maxPagesToFetch ? totalPages : _maxPagesToFetch;
        for (var page = 2; page <= maxPage; page++) {
          try {
            final pageResponse = await _dioClient.get<dynamic>(
              path,
              queryParameters: <String, dynamic>{
                'limit': _pageLimit,
                'page': page,
              },
            );
            final pageRawItems = _extractMatchList(pageResponse.data);
            _addParsedMatches(
              rawItems: pageRawItems,
              matchesById: matchesById,
              presentLeagueIds: presentLeagueIds,
              presentLeagueNames: presentLeagueNames,
            );
          } catch (error) {
            debugPrint(
              '[MatchesRemoteDatasource] No se pudo cargar página $page de $path: $error',
            );
            break;
          }
        }
      }

      // Si hay menos de 3 ligas distintas, consulta GET /leagues para identificar
      // las principales ligas disponibles y buscar sus partidos en esa fecha.
      if (presentLeagueNames.length < _minDistinctLeagues) {
        await _enrichWithTopLeagues(
          path: path,
          matchesById: matchesById,
          presentLeagueIds: presentLeagueIds,
          presentLeagueNames: presentLeagueNames,
        );
      }

      return matchesById.values.toList(growable: false);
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
      debugPrint(
        '[MatchesRemoteDatasource] JSON crudo de $path: ${jsonEncode(rawMatch)}',
      );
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

  Future<void> _enrichWithTopLeagues({
    required String path,
    required Map<String, MatchModel> matchesById,
    required Set<String> presentLeagueIds,
    required Set<String> presentLeagueNames,
  }) async {
    final leagues = await _fetchAvailableLeagues();
    if (leagues.isEmpty) {
      return;
    }

    final candidateLeagues = leagues
        .where((_LeagueSummary league) {
          final normalizedName = LeaguePriority.normalizeName(league.name);
          final alreadyById = presentLeagueIds.contains(league.id);
          final alreadyByName = presentLeagueNames.contains(normalizedName);
          return !alreadyById && !alreadyByName;
        })
        .take(_maxFallbackLeagueQueries)
        .toList(growable: false);

    if (candidateLeagues.isEmpty) {
      return;
    }

    final leagueResponses = await Future.wait<List<Map<String, dynamic>>>(
      candidateLeagues.map((_LeagueSummary league) async {
        try {
          final leagueResponse = await _dioClient.get<dynamic>(
            path,
            queryParameters: <String, dynamic>{
              'limit': _pageLimit,
              'page': 1,
              'league_id': league.id,
            },
          );
          return _extractMatchList(leagueResponse.data);
        } catch (error) {
          debugPrint(
            '[MatchesRemoteDatasource] Error consultando liga ${league.name} (${league.id}) en $path: $error',
          );
          return const <Map<String, dynamic>>[];
        }
      }),
    );

    for (final rawItems in leagueResponses) {
      _addParsedMatches(
        rawItems: rawItems,
        matchesById: matchesById,
        presentLeagueIds: presentLeagueIds,
        presentLeagueNames: presentLeagueNames,
      );
    }
  }

  Future<List<_LeagueSummary>> _fetchAvailableLeagues() async {
    if (_cachedLeagues != null) {
      return _cachedLeagues!;
    }

    try {
      final response = await _dioClient.get<dynamic>(
        '/leagues',
        queryParameters: const <String, dynamic>{
          'limit': _pageLimit,
          'page': 1,
        },
      );
      final rawLeagues = _extractLeagueList(response.data);
      final parsed = <_LeagueSummary>[];

      for (final item in rawLeagues) {
        // Ignora objetos que parezcan partidos en lugar de ligas.
        if (item.containsKey('home_team') || item.containsKey('away_team')) {
          continue;
        }
        final id = (item['league_id'] ?? item['id'])?.toString().trim();
        final name =
            (item['competition_name'] ?? item['league_name'] ?? item['name'])
                ?.toString()
                .trim();
        final country =
            (item['country'] ?? item['country_name'] ?? '').toString().trim();

        if (id != null && id.isNotEmpty && name != null && name.isNotEmpty) {
          parsed.add(
            _LeagueSummary(id: id, name: name, country: country),
          );
        }
      }

      parsed.sort(
        (_LeagueSummary a, _LeagueSummary b) => LeaguePriority.compare(
          leagueA: a.name,
          countryA: a.country,
          leagueB: b.name,
          countryB: b.country,
        ),
      );

      _cachedLeagues = parsed;
      return parsed;
    } catch (error) {
      debugPrint(
        '[MatchesRemoteDatasource] No se pudo consultar /leagues: $error',
      );
      return const <_LeagueSummary>[];
    }
  }

  void _addParsedMatches({
    required List<Map<String, dynamic>> rawItems,
    required Map<String, MatchModel> matchesById,
    required Set<String> presentLeagueIds,
    required Set<String> presentLeagueNames,
  }) {
    for (final rawItem in rawItems) {
      final match = MatchModel.fromJson(rawItem);
      final dedupKey = match.id.isNotEmpty
          ? match.id
          : '${match.leagueName}|${match.homeTeam}|${match.awayTeam}|${match.startTimeUtc?.millisecondsSinceEpoch ?? 0}';
      matchesById.putIfAbsent(dedupKey, () => match);

      final leagueId = _extractLeagueId(rawItem);
      if (leagueId != null) {
        presentLeagueIds.add(leagueId);
      }

      final normalizedLeague = LeaguePriority.normalizeName(match.leagueName);
      if (normalizedLeague.isNotEmpty) {
        presentLeagueNames.add(normalizedLeague);
      }
    }
  }

  static String? _extractLeagueId(Map<String, dynamic> rawMatch) {
    final leagueNode = rawMatch['league'];
    if (leagueNode is Map) {
      final id = (leagueNode['league_id'] ?? leagueNode['id'])
          ?.toString()
          .trim();
      if (id != null && id.isNotEmpty && id.toLowerCase() != 'null') {
        return id;
      }
    }
    final direct = (rawMatch['league_id'] ?? rawMatch['leagueId'])
        ?.toString()
        .trim();
    if (direct != null && direct.isNotEmpty && direct.toLowerCase() != 'null') {
      return direct;
    }
    return null;
  }

  static int _extractTotalPages(dynamic payload) {
    if (payload is! Map) return 1;
    final meta = payload['meta'];
    if (meta is Map) {
      final pagination = meta['pagination'];
      if (pagination is Map) {
        final raw = pagination['total_pages'] ?? pagination['last_page'];
        final parsed = int.tryParse(raw?.toString() ?? '');
        if (parsed != null && parsed > 0) return parsed;
      }
      final rawMeta = meta['total_pages'] ?? meta['last_page'];
      final parsedMeta = int.tryParse(rawMeta?.toString() ?? '');
      if (parsedMeta != null && parsedMeta > 0) return parsedMeta;
    }
    return 1;
  }

  static List<Map<String, dynamic>> _extractLeagueList(dynamic payload) {
    if (payload == null) {
      return const <Map<String, dynamic>>[];
    }
    if (payload is List) {
      return _normalizeMapList(payload);
    }
    if (payload is Map) {
      final dataNode = payload['data'];
      if (dataNode is List) {
        return _normalizeMapList(dataNode);
      }
      if (dataNode is Map) {
        final nested =
            dataNode['leagues'] ?? dataNode['data'] ?? dataNode['items'];
        if (nested is List) {
          return _normalizeMapList(nested);
        }
      }
    }
    return const <Map<String, dynamic>>[];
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
              normalizedData.containsKey('home') ||
              normalizedData.containsKey('home_team_name') ||
              normalizedData.containsKey('home_name') ||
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

class _LeagueSummary {
  const _LeagueSummary({
    required this.id,
    required this.name,
    required this.country,
  });

  final String id;
  final String name;
  final String country;
}
