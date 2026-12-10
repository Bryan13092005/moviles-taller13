import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/core/network/dio_client.dart';
import 'package:football_matches_app/features/matches/data/datasources/matches_remote_datasource.dart';
import 'package:football_matches_app/features/matches/data/models/match_model.dart';
import 'package:football_matches_app/features/matches/data/repositories/matches_repository_impl.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/repositories/matches_repository.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_matches_by_date.dart';
import 'package:football_matches_app/features/matches/presentation/pages/matches_page.dart';
import 'package:material_ui/material_ui.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<RequestOptions> requests = <RequestOptions>[];
  RequestOptions? get lastRequestOptions =>
      requests.isEmpty ? null : requests.last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _FakeMatchesRepository implements MatchesRepository {
  _FakeMatchesRepository(this._handler);

  final Future<List<MatchEntity>> Function(DateTime date) _handler;
  DateTime? lastRequestedDate;

  @override
  Future<List<MatchEntity>> getMatchesByDate(DateTime date) {
    lastRequestedDate = date;
    return _handler(date);
  }

  @override
  Future<MatchEntity> getMatchDetail(String matchId) {
    throw UnimplementedError('getMatchDetail no requerido en pruebas de HU-01');
  }
}

void main() {
  group('MatchEntity (Domain)', () {
    test('muestra "vs" cuando el partido no ha comenzado o sin marcador', () {
      final upcoming = MatchEntity(
        id: '101',
        leagueName: 'Premier League',
        countryName: 'England',
        homeTeam: 'Arsenal',
        awayTeam: 'Chelsea',
        homeScore: null,
        awayScore: null,
        status: 'NS',
        startTimeUtc: DateTime.utc(2026, 12, 10, 18, 30),
      );

      expect(upcoming.hasStarted, isFalse);
      expect(upcoming.shouldShowVs, isTrue);
      expect(upcoming.scoreOrVs, 'vs');
      expect(upcoming.localStartTime, upcoming.startTimeUtc?.toLocal());
    });

    test('muestra marcador cuando el partido ya comenzó y tiene goles', () {
      final liveMatch = MatchEntity(
        id: '102',
        leagueName: 'La Liga',
        countryName: 'Spain',
        homeTeam: 'Real Madrid',
        awayTeam: 'Barcelona',
        homeScore: 2,
        awayScore: 1,
        status: 'LIVE',
        startTimeUtc: DateTime.utc(2026, 12, 10, 20, 0),
        round: 'Jornada 15',
        venue: 'Santiago Bernabéu',
      );

      expect(liveMatch.hasStarted, isTrue);
      expect(liveMatch.shouldShowVs, isFalse);
      expect(liveMatch.scoreOrVs, '2 - 1');
    });

    test('respeta estado NS aunque la API envíe ceros por defecto', () {
      final scheduledWithZeros = MatchEntity(
        id: '103',
        leagueName: 'Serie A',
        countryName: 'Italy',
        homeTeam: 'Inter',
        awayTeam: 'Milan',
        homeScore: 0,
        awayScore: 0,
        status: 'SCHEDULED',
        startTimeUtc: DateTime.utc(2026, 12, 10, 19, 45),
      );

      expect(scheduledWithZeros.hasStarted, isFalse);
      expect(scheduledWithZeros.scoreOrVs, 'vs');
    });
  });

  group('MatchModel & MatchesRemoteDatasource (Data)', () {
    test('parsea JSON anidado estilo Footballdata.io correctamente', () {
      final model = MatchModel.fromJson(<String, dynamic>{
        'id': 98765,
        'league': <String, dynamic>{
          'name': 'Premier League',
          'country': 'England',
        },
        'home_team': <String, dynamic>{'id': 1, 'name': 'Liverpool'},
        'away_team': <String, dynamic>{'id': 2, 'name': 'Manchester City'},
        'scores': <String, dynamic>{'home_score': 3, 'away_score': 2},
        'status': 'FT',
        'date': '2026-12-10',
        'time': '20:00:00',
        'round': 'Regular Season - 16',
        'venue': <String, dynamic>{'name': 'Anfield'},
      });

      expect(model.id, '98765');
      expect(model.leagueName, 'Premier League');
      expect(model.countryName, 'England');
      expect(model.homeTeam, 'Liverpool');
      expect(model.awayTeam, 'Manchester City');
      expect(model.homeScore, 3);
      expect(model.awayScore, 2);
      expect(model.status, 'FT');
      expect(model.startTimeUtc, DateTime.utc(2026, 12, 10, 20, 0));
      expect(model.round, 'Regular Season - 16');
      expect(model.venue, 'Anfield');
    });

    test('consume GET /matches/date/YYYY-MM-DD y extrae lista en data', () async {
      final client = DioClient(apiKeyProvider: () => 'test_key');
      final adapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '''
          {
            "success": true,
            "data": [
              {
                "id": 1,
                "league": {"name": "La Liga", "country": "Spain"},
                "home_team": {"name": "Real Betis"},
                "away_team": {"name": "Sevilla"},
                "scores": {"home_score": null, "away_score": null},
                "status": "NS",
                "utc_date": "2026-12-10T17:00:00Z"
              }
            ]
          }
          ''',
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        ),
      );
      client.dio.httpClientAdapter = adapter;

      final datasource = MatchesRemoteDatasourceImpl(client);
      final repository = MatchesRepositoryImpl(datasource);
      final useCase = GetMatchesByDate(repository);

      final matches = await useCase(DateTime(2026, 12, 10));

      expect(adapter.requests.first.path, '/matches/date/2026-12-10');
      expect(adapter.requests.first.queryParameters['limit'], 100);
      expect(adapter.requests.first.queryParameters['page'], 1);
      expect(matches, hasLength(1));
      expect(matches.first.homeTeam, 'Real Betis');
      expect(matches.first.awayTeam, 'Sevilla');
      expect(matches.first.scoreOrVs, 'vs');
    });

    test('parsea el esquema real de Footballdata.io v1 (team_name, match_date, date_unix, competition_name, stadium_name, game_week)', () {
      final realApiMatch = MatchModel.fromJson(<String, dynamic>{
        'match_id': 3736308145,
        'match_date': '2026-12-10 17:45:00',
        'date_unix': 1796924700,
        'status': 'complete',
        'status_localized': 'Finished',
        'game_week': 6,
        'league': <String, dynamic>{
          'league_id': 46,
          'name': 'Europe UEFA Europa League',
          'country': 'Europe',
          'competition_name': 'UEFA Europa League',
          'image': 'https://footballdata.io/img/league/europe-uefa-europa-league.png',
        },
        'home_team': <String, dynamic>{
          'team_id': 374,
          'team_name': 'Olympique Marseille',
          'team_logo': 'https://footballdata.io/img/team/olympique-de-marseille.png',
        },
        'away_team': <String, dynamic>{
          'team_id': 251,
          'team_name': 'Celta de Vigo',
          'team_logo': 'https://footballdata.io/img/team/real-club-celta-de-vigo.png',
        },
        'score': <String, dynamic>{'home': 1, 'away': 1},
        'venue': <String, dynamic>{
          'stadium_name': 'Stade Vélodrome',
        },
      });

      expect(realApiMatch.id, '3736308145');
      expect(realApiMatch.leagueName, 'UEFA Europa League');
      expect(realApiMatch.countryName, 'Europe');
      expect(realApiMatch.homeTeam, 'Olympique Marseille');
      expect(realApiMatch.awayTeam, 'Celta de Vigo');
      expect(
        realApiMatch.homeTeamLogo,
        'https://footballdata.io/img/team/olympique-de-marseille.png',
      );
      expect(
        realApiMatch.awayTeamLogo,
        'https://footballdata.io/img/team/real-club-celta-de-vigo.png',
      );
      expect(
        realApiMatch.leagueLogo,
        'https://footballdata.io/img/league/europe-uefa-europa-league.png',
      );
      expect(realApiMatch.scoreOrVs, '1 - 1');
      expect(realApiMatch.status, 'Finished');
      expect(realApiMatch.round, 'Jornada 6');
      expect(realApiMatch.venue, 'Stade Vélodrome');
      expect(realApiMatch.startTimeUtc, DateTime.utc(2026, 12, 10, 17, 45));
      expect(realApiMatch.hasStartTime, isTrue);
      expect(realApiMatch.formattedLocalTime, isNot('--:--'));
    });

    test('parsea variantes planas/anidadas de equipos y nunca usa DateTime.now() si falta hora (--:--)', () {
      final flatNamesNoTime = MatchModel.fromJson(<String, dynamic>{
        'id': 'flat-1',
        'league_name': 'Premier League',
        'home_name': 'Arsenal FC',
        'away_name': 'Liverpool FC',
        'status': 'incomplete',
        'status_localized': 'Scheduled',
        'score': <String, dynamic>{'home': 0, 'away': 0},
      });

      expect(flatNamesNoTime.homeTeam, 'Arsenal FC');
      expect(flatNamesNoTime.awayTeam, 'Liverpool FC');
      expect(flatNamesNoTime.scoreOrVs, 'vs');
      expect(flatNamesNoTime.startTimeUtc, isNull);
      expect(flatNamesNoTime.hasStartTime, isFalse);
      expect(flatNamesNoTime.formattedLocalTime, '--:--');
      expect(flatNamesNoTime.formattedLocalDate, '--');

      final nestedHomeWithUnix = MatchModel.fromJson(<String, dynamic>{
        'id': 'nested-2',
        'league': 'La Liga',
        'home': <String, dynamic>{'name': 'Villarreal'},
        'away': <String, dynamic>{'name': 'Valencia'},
        'status': 'NS',
        'date_unix': 1797080400,
      });

      expect(nestedHomeWithUnix.homeTeam, 'Villarreal');
      expect(nestedHomeWithUnix.awayTeam, 'Valencia');
      expect(nestedHomeWithUnix.startTimeUtc, DateTime.utc(2026, 12, 12, 13, 0));
      expect(nestedHomeWithUnix.hasStartTime, isTrue);
    });

    test('consulta GET /leagues y enriquece partidos de ligas principales cuando hay menos de 3 ligas', () async {
      final client = DioClient(apiKeyProvider: () => 'test_key');
      final adapter = _StubAdapter((RequestOptions options) async {
        if (options.path == '/leagues') {
          return ResponseBody.fromString(
            '''
            {
              "success": true,
              "data": [
                {"league_id": 46, "league_name": "UEFA Europa League", "country": "Europe"},
                {"league_id": 15, "league_name": "Premier League", "country": "England"},
                {"league_id": 10, "league_name": "La Liga", "country": "Spain"},
                {"league_id": 45, "league_name": "UEFA Champions League", "country": "Europe"}
              ]
            }
            ''',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        }

        final leagueId = options.queryParameters['league_id']?.toString();
        if (leagueId == '15') {
          return ResponseBody.fromString(
            '''
            {
              "success": true,
              "data": {
                "date": "2026-12-12",
                "matches": [
                  {
                    "match_id": 201,
                    "match_date": "2026-12-12 15:00:00",
                    "status": "incomplete",
                    "status_localized": "Scheduled",
                    "league": {"league_id": 15, "competition_name": "Premier League", "country": "England"},
                    "home_team": {"team_name": "Liverpool"},
                    "away_team": {"team_name": "Leeds United"},
                    "score": {"home": 0, "away": 0}
                  }
                ]
              }
            }
            ''',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        }

        if (leagueId == '10') {
          return ResponseBody.fromString(
            '''
            {
              "success": true,
              "data": {
                "date": "2026-12-12",
                "matches": [
                  {
                    "match_id": 202,
                    "match_date": "2026-12-12 13:00:00",
                    "status": "incomplete",
                    "status_localized": "Scheduled",
                    "league": {"league_id": 10, "competition_name": "La Liga", "country": "Spain"},
                    "home_team": {"team_name": "Levante UD"},
                    "away_team": {"team_name": "Deportivo Alavés"},
                    "score": {"home": 0, "away": 0}
                  }
                ]
              }
            }
            ''',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        }

        if (leagueId == '45') {
          return ResponseBody.fromString(
            '{"success": true, "data": {"date": "2026-12-12", "matches": []}}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        }

        // Respuesta inicial sin league_id: solo trae 1 liga (Europa League)
        return ResponseBody.fromString(
          '''
          {
            "success": true,
            "data": {
              "date": "2026-12-12",
              "matches": [
                {
                  "match_id": 200,
                  "match_date": "2026-12-12 17:45:00",
                  "status": "complete",
                  "status_localized": "Finished",
                  "league": {"league_id": 46, "competition_name": "UEFA Europa League", "country": "Europe"},
                  "home_team": {"team_name": "Olympique Marseille"},
                  "away_team": {"team_name": "Celta de Vigo"},
                  "score": {"home": 1, "away": 1}
                }
              ]
            },
            "meta": {"pagination": {"page": 1, "limit": 100, "total": 1, "total_pages": 1}}
          }
          ''',
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      });
      client.dio.httpClientAdapter = adapter;

      final datasource = MatchesRemoteDatasourceImpl(client);
      final matches = await datasource.getMatchesByDate(DateTime(2026, 12, 12));

      expect(adapter.requests.first.queryParameters['limit'], 100);
      expect(adapter.requests.first.queryParameters['page'], 1);
      expect(
        adapter.requests.any((RequestOptions r) => r.path == '/leagues'),
        isTrue,
      );
      expect(matches, hasLength(3));
      expect(
        matches.map((MatchModel m) => m.leagueName).toSet(),
        containsAll(<String>{
          'UEFA Europa League',
          'Premier League',
          'La Liga',
        }),
      );
    });

    test('soporta data paginada (data.data) y propaga RateLimitException', () async {
      final client = DioClient(apiKeyProvider: () => 'test_key');
      client.dio.httpClientAdapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '''
          {
            "success": true,
            "data": {
              "current_page": 1,
              "data": [
                {
                  "id": 2,
                  "league_name": "Serie A",
                  "country_name": "Italy",
                  "home_team": "Napoli",
                  "away_team": "Roma",
                  "home_score": 1,
                  "away_score": 0,
                  "status": "FT",
                  "utc_date": "2026-12-10T19:00:00Z"
                }
              ]
            }
          }
          ''',
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        ),
      );

      final repository = MatchesRepositoryImpl(
        MatchesRemoteDatasourceImpl(client),
      );
      final matches = await repository.getMatchesByDate(DateTime(2026, 12, 10));
      expect(matches, hasLength(1));
      expect(matches.first.leagueName, 'Serie A');
      expect(matches.first.scoreOrVs, '1 - 0');

      client.dio.httpClientAdapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '{"success": false, "error": {"code": "RATE_LIMIT", "message": "Too many"}}',
          429,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        ),
      );

      await expectLater(
        () => repository.getMatchesByDate(DateTime(2026, 12, 10)),
        throwsA(isA<RateLimitException>()),
      );
    });
  });

  group('MatchesPage (Presentation - HU-01)', () {
    testWidgets('Escenario 4: muestra CircularProgressIndicator centrado mientras carga', (
      WidgetTester tester,
    ) async {
      final completer = Completer<List<MatchEntity>>();
      final repository = _FakeMatchesRepository((_) => completer.future);

      await tester.pumpWidget(
        MaterialApp(
          home: MatchesPage(
            getMatchesByDate: GetMatchesByDate(repository),
            initialDate: DateTime(2026, 12, 10),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      completer.complete(const <MatchEntity>[]);
      await tester.pumpAndSettle();
    });

    testWidgets('Escenario 1: muestra partidos agrupados por liga con marcador/vs y hora local', (
      WidgetTester tester,
    ) async {
      final utcTime1 = DateTime.utc(2026, 12, 10, 18, 0);
      final utcTime2 = DateTime.utc(2026, 12, 10, 20, 30);

      final match1 = MatchEntity(
        id: '1',
        leagueName: 'Premier League',
        countryName: 'England',
        homeTeam: 'Arsenal',
        awayTeam: 'Chelsea',
        homeScore: 2,
        awayScore: 1,
        status: 'LIVE',
        startTimeUtc: utcTime1,
      );
      final match2 = MatchEntity(
        id: '2',
        leagueName: 'La Liga',
        countryName: 'Spain',
        homeTeam: 'Real Madrid',
        awayTeam: 'Atlético',
        status: 'NS',
        startTimeUtc: utcTime2,
      );

      final repository = _FakeMatchesRepository(
        (_) async => <MatchEntity>[match1, match2],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MatchesPage(
            getMatchesByDate: GetMatchesByDate(repository),
            initialDate: DateTime(2026, 12, 10),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Premier League'), findsOneWidget);
      expect(find.text('La Liga'), findsOneWidget);
      expect(find.text('Arsenal'), findsOneWidget);
      expect(find.text('Chelsea'), findsOneWidget);
      expect(find.text('2 - 1'), findsOneWidget);
      expect(find.text('Real Madrid'), findsOneWidget);
      expect(find.text('Atlético'), findsOneWidget);
      expect(find.text('vs'), findsOneWidget);
      expect(find.text(match1.formattedLocalTime), findsOneWidget);
      expect(find.text(match2.formattedLocalTime), findsOneWidget);
    });

    testWidgets('Escenario 2: muestra mensaje exacto cuando no hay partidos', (
      WidgetTester tester,
    ) async {
      final repository = _FakeMatchesRepository(
        (_) async => const <MatchEntity>[],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: MatchesPage(
            getMatchesByDate: GetMatchesByDate(repository),
            initialDate: DateTime(2026, 12, 10),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('No hay partidos programados para esta fecha'),
        findsOneWidget,
      );
    });

    testWidgets('Escenario 3: muestra mensaje comprensible ante AppException y permite reintentar', (
      WidgetTester tester,
    ) async {
      var attempts = 0;
      final repository = _FakeMatchesRepository((_) async {
        attempts++;
        if (attempts == 1) {
          throw const NetworkException(
            userMessage:
                'No se pudo conectar con el servidor. Verifica tu conexión a internet.',
            technicalDetail: 'DioExceptionType.connectionError',
          );
        }
        return const <MatchEntity>[];
      });

      await tester.pumpWidget(
        MaterialApp(
          home: MatchesPage(
            getMatchesByDate: GetMatchesByDate(repository),
            initialDate: DateTime(2026, 12, 10),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'No se pudo conectar con el servidor. Verifica tu conexión a internet.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(
        find.text('No hay partidos programados para esta fecha'),
        findsOneWidget,
      );
    });

    testWidgets('Ordena ligas por prioridad y muestra contador real de partidos por liga', (
      WidgetTester tester,
    ) async {
      final matches = <MatchEntity>[
        MatchEntity(
          id: '10',
          leagueName: 'Liga Secundaria',
          countryName: 'Other',
          homeTeam: 'Equipo A',
          awayTeam: 'Equipo B',
          status: 'NS',
          startTimeUtc: DateTime.utc(2026, 12, 12, 12, 0),
        ),
        MatchEntity(
          id: '11',
          leagueName: 'Premier League',
          countryName: 'England',
          homeTeam: 'Liverpool',
          awayTeam: 'Leeds United',
          status: 'Scheduled',
          startTimeUtc: DateTime.utc(2026, 12, 12, 15, 0),
        ),
        MatchEntity(
          id: '12',
          leagueName: 'Premier League',
          countryName: 'England',
          homeTeam: 'Arsenal',
          awayTeam: 'Chelsea',
          status: 'Scheduled',
          startTimeUtc: DateTime.utc(2026, 12, 12, 17, 30),
        ),
        MatchEntity(
          id: '13',
          leagueName: 'UEFA Champions League',
          countryName: 'Europe',
          homeTeam: 'Real Madrid',
          awayTeam: 'Bayern',
          status: 'Scheduled',
          startTimeUtc: DateTime.utc(2026, 12, 12, 20, 0),
        ),
      ];

      final repository = _FakeMatchesRepository((_) async => matches);

      await tester.pumpWidget(
        MaterialApp(
          home: MatchesPage(
            getMatchesByDate: GetMatchesByDate(repository),
            initialDate: DateTime(2026, 12, 12),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final uclTop = tester.getTopLeft(find.text('UEFA Champions League')).dy;
      final eplTop = tester.getTopLeft(find.text('Premier League')).dy;
      final secondaryTop = tester.getTopLeft(find.text('Liga Secundaria')).dy;

      expect(uclTop, lessThan(eplTop));
      expect(eplTop, lessThan(secondaryTop));
      expect(find.text('2 partidos'), findsOneWidget);
      expect(find.text('1 partido'), findsNWidgets(2));
      expect(find.byKey(const Key('match_card_home_logo_11')), findsOneWidget);
      expect(find.byKey(const Key('match_card_away_logo_11')), findsOneWidget);
    });
  });
}
