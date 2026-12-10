import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/core/network/dio_client.dart';
import 'package:football_matches_app/features/matches/data/datasources/matches_remote_datasource.dart';
import 'package:football_matches_app/features/matches/data/repositories/matches_repository_impl.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/repositories/matches_repository.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_match_detail.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_matches_by_date.dart';
import 'package:football_matches_app/features/matches/presentation/pages/match_detail_page.dart';
import 'package:football_matches_app/features/matches/presentation/pages/matches_page.dart';
import 'package:material_ui/material_ui.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  RequestOptions? lastRequestOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    lastRequestOptions = options;
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _TrackingMatchesRepository implements MatchesRepository {
  _TrackingMatchesRepository({
    required this.onGetMatchesByDate,
    required this.onGetMatchDetail,
  });

  final Future<List<MatchEntity>> Function(DateTime date) onGetMatchesByDate;
  final Future<MatchEntity> Function(String matchId) onGetMatchDetail;

  final List<DateTime> requestedDates = <DateTime>[];
  final List<String> requestedMatchIds = <String>[];

  @override
  Future<List<MatchEntity>> getMatchesByDate(DateTime date) {
    requestedDates.add(date);
    return onGetMatchesByDate(date);
  }

  @override
  Future<MatchEntity> getMatchDetail(String matchId) {
    requestedMatchIds.add(matchId);
    return onGetMatchDetail(matchId);
  }
}

String _formatDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

DateTime _pickAnotherDayInCurrentMonth(DateTime today) {
  if (today.day > 1) {
    return DateTime(today.year, today.month, today.day - 1);
  }
  return DateTime(today.year, today.month, today.day + 1);
}

void main() {
  group('GetMatchDetail & MatchesRemoteDatasource (Domain / Data - HU-03)', () {
    test('consume GET /matches/{match_id} y parsea con MatchModel.fromJson', () async {
      final client = DioClient(apiKeyProvider: () => 'test_key');
      final adapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '''
          {
            "success": true,
            "data": {
              "id": 554433,
              "league": {"name": "La Liga", "country": "Spain"},
              "home_team": {"name": "Real Madrid"},
              "away_team": {"name": "FC Barcelona"},
              "scores": {"home_score": 3, "away_score": 1},
              "status": "FT",
              "utc_date": "2026-12-10T20:00:00Z",
              "round": "Jornada 16",
              "venue": {"name": "Estadio Santiago Bernabéu"}
            }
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
      final useCase = GetMatchDetail(repository);

      final match = await useCase('554433');

      expect(adapter.lastRequestOptions?.path, '/matches/554433');
      expect(match.id, '554433');
      expect(match.homeTeam, 'Real Madrid');
      expect(match.awayTeam, 'FC Barcelona');
      expect(match.scoreOrVs, '3 - 1');
      expect(match.leagueName, 'La Liga');
      expect(match.countryName, 'Spain');
      expect(match.round, 'Jornada 16');
      expect(match.venue, 'Estadio Santiago Bernabéu');
      expect(match.startTimeUtc, DateTime.utc(2026, 12, 10, 20, 0));
    });

    test('normaliza URLs de escudos con prefijo de país del endpoint GET /matches/{match_id}', () async {
      final client = DioClient(apiKeyProvider: () => 'test_key');
      client.dio.httpClientAdapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '''
          {
            "success": true,
            "data": {
              "match_id": 3736308145,
              "match_date": "2026-12-10 17:45:00",
              "date_unix": 1796924700,
              "status": "complete",
              "status_localized": "Finished",
              "game_week": 6,
              "league": {
                "league_id": 46,
                "league_name": "UEFA Europa League",
                "country": "Europe",
                "league_image": "https://footballdata.io/img/league/europe-uefa-europa-league.png"
              },
              "home_team": {
                "team_id": 374,
                "team_name": "Olympique de Marseille",
                "seo_slug": "olympique-de-marseille",
                "team_logo": "https://footballdata.io/img/team/france-olympique-de-marseille.png",
                "country": "France"
              },
              "away_team": {
                "team_id": 251,
                "team_name": "Real Club Celta de Vigo",
                "seo_slug": "real-club-celta-de-vigo",
                "team_logo": "https://footballdata.io/img/team/spain-real-club-celta-de-vigo.png",
                "country": "Spain"
              },
              "score": {"home": 1, "away": 1},
              "venue": {"name": "Stade Vélodrome"}
            }
          }
          ''',
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        ),
      );

      final useCase = GetMatchDetail(
        MatchesRepositoryImpl(MatchesRemoteDatasourceImpl(client)),
      );
      final match = await useCase('3736308145');

      expect(
        match.homeTeamLogo,
        'https://footballdata.io/img/team/olympique-de-marseille.png',
      );
      expect(
        match.awayTeamLogo,
        'https://footballdata.io/img/team/real-club-celta-de-vigo.png',
      );
      expect(
        match.leagueLogo,
        'https://footballdata.io/img/league/europe-uefa-europa-league.png',
      );
    });

    test('propaga ServerException ante HTTP 404 en GET /matches/{match_id}', () async {
      final client = DioClient(apiKeyProvider: () => 'test_key');
      client.dio.httpClientAdapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '{"success": false, "error": {"code": "NOT_FOUND", "message": "Match not found"}}',
          404,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        ),
      );

      final useCase = GetMatchDetail(
        MatchesRepositoryImpl(MatchesRemoteDatasourceImpl(client)),
      );

      await expectLater(
        () => useCase('999999'),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });
  });

  group('MatchDetailPage & Navegación (Presentation - HU-03)', () {
    testWidgets(
      'Escenarios 1 y 2: al tocar MatchCard navega a MatchDetailPage, muestra carga y detalle completo',
      (WidgetTester tester) async {
        final detailCompleter = Completer<MatchEntity>();
        final utcKickoff = DateTime.utc(2026, 12, 10, 19, 30);

        final listMatch = MatchEntity(
          id: 'match-77',
          leagueName: 'Premier League',
          countryName: 'England',
          homeTeam: 'Arsenal',
          awayTeam: 'Chelsea',
          homeScore: 2,
          awayScore: 1,
          status: 'LIVE',
          startTimeUtc: utcKickoff,
        );

        final detailMatch = MatchEntity(
          id: 'match-77',
          leagueName: 'Premier League',
          countryName: 'England',
          homeTeam: 'Arsenal FC',
          awayTeam: 'Chelsea FC',
          homeScore: 2,
          awayScore: 1,
          status: 'LIVE',
          startTimeUtc: utcKickoff,
          round: 'Regular Season - 16',
          venue: 'Emirates Stadium',
        );

        final repository = _TrackingMatchesRepository(
          onGetMatchesByDate: (_) async => <MatchEntity>[listMatch],
          onGetMatchDetail: (_) => detailCompleter.future,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MatchesPage(
              getMatchesByDate: GetMatchesByDate(repository),
              getMatchDetail: GetMatchDetail(repository),
              initialDate: DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Toca la tarjeta del partido.
        await tester.tap(find.text('Arsenal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(MatchDetailPage), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(repository.requestedMatchIds, <String>['match-77']);

        detailCompleter.complete(detailMatch);
        await tester.pumpAndSettle();

        expect(find.text('Arsenal FC'), findsOneWidget);
        expect(find.text('Chelsea FC'), findsOneWidget);
        expect(find.byKey(const Key('match_detail_home_logo')), findsOneWidget);
        expect(find.byKey(const Key('match_detail_away_logo')), findsOneWidget);
        expect(find.text('2 - 1'), findsOneWidget);
        expect(find.text('Premier League'), findsOneWidget);
        expect(find.text('England'), findsOneWidget);
        expect(find.text('Regular Season - 16'), findsOneWidget);
        expect(find.text('Emirates Stadium'), findsOneWidget);
        expect(find.text(detailMatch.formattedLocalDate), findsOneWidget);
        expect(find.text(detailMatch.formattedLocalTime), findsOneWidget);
      },
    );

    testWidgets(
      'Escenario 2 (partido no iniciado): muestra "vs" cuando el partido aún no ha comenzado',
      (WidgetTester tester) async {
        final upcomingMatch = MatchEntity(
          id: 'match-88',
          leagueName: 'Serie A',
          countryName: 'Italy',
          homeTeam: 'Inter Milan',
          awayTeam: 'AC Milan',
          status: 'NS',
          startTimeUtc: DateTime.utc(2026, 12, 10, 20, 45),
          round: 'Jornada 15',
          venue: 'San Siro',
        );

        final repository = _TrackingMatchesRepository(
          onGetMatchesByDate: (_) async => const <MatchEntity>[],
          onGetMatchDetail: (_) async => upcomingMatch,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MatchDetailPage(
              matchId: 'match-88',
              getMatchDetail: GetMatchDetail(repository),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Inter Milan'), findsOneWidget);
        expect(find.text('AC Milan'), findsOneWidget);
        expect(find.text('vs'), findsOneWidget);
        expect(find.text('Serie A'), findsOneWidget);
        expect(find.text('Italy'), findsOneWidget);
        expect(find.text('Jornada 15'), findsOneWidget);
        expect(find.text('San Siro'), findsOneWidget);
        expect(find.text(upcomingMatch.formattedLocalDate), findsOneWidget);
        expect(find.text(upcomingMatch.formattedLocalTime), findsOneWidget);
      },
    );

    testWidgets(
      'Escenario 3: regresar desde AppBar o Navigator.pop conserva _selectedDate y la lista sin recargar',
      (WidgetTester tester) async {
        final today = DateUtils.dateOnly(DateTime.now());
        final targetDate = _pickAnotherDayInCurrentMonth(today);

        final todayMatch = MatchEntity(
          id: 'today-1',
          leagueName: 'Ligue 1',
          countryName: 'France',
          homeTeam: 'PSG',
          awayTeam: 'Lyon',
          status: 'NS',
          startTimeUtc: DateTime.utc(today.year, today.month, today.day, 18, 0),
        );

        final targetDateMatch = MatchEntity(
          id: 'target-99',
          leagueName: 'Bundesliga',
          countryName: 'Germany',
          homeTeam: 'Bayern Munich',
          awayTeam: 'Borussia Dortmund',
          homeScore: 4,
          awayScore: 2,
          status: 'FT',
          startTimeUtc: DateTime.utc(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            19,
            0,
          ),
          round: 'Jornada 14',
          venue: 'Allianz Arena',
        );

        final repository = _TrackingMatchesRepository(
          onGetMatchesByDate: (DateTime date) async {
            if (DateUtils.isSameDay(date, today)) {
              return <MatchEntity>[todayMatch];
            }
            return <MatchEntity>[targetDateMatch];
          },
          onGetMatchDetail: (_) async => targetDateMatch,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MatchesPage(
              getMatchesByDate: GetMatchesByDate(repository),
              getMatchDetail: GetMatchDetail(repository),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Cambia la fecha seleccionada usando el DatePicker.
        await tester.tap(find.byKey(const Key('date_selector_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('${targetDate.day}'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(repository.requestedDates, hasLength(2));
        expect(find.text(_formatDate(targetDate)), findsOneWidget);
        expect(find.text('Bayern Munich'), findsOneWidget);

        // Navega al detalle y regresa usando el botón atrás del AppBar.
        await tester.tap(find.text('Bayern Munich'));
        await tester.pumpAndSettle();

        expect(find.byType(MatchDetailPage), findsOneWidget);
        expect(find.text('Allianz Arena'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();

        expect(find.byType(MatchDetailPage), findsNothing);
        expect(find.byType(MatchesPage), findsOneWidget);
        expect(find.text(_formatDate(targetDate)), findsOneWidget);
        expect(find.text('Bayern Munich'), findsOneWidget);
        expect(find.text('4 - 2'), findsOneWidget);
        expect(repository.requestedDates, hasLength(2));

        // Navega de nuevo al detalle y regresa usando Navigator.pop (botón del sistema).
        await tester.tap(find.text('Bayern Munich'));
        await tester.pumpAndSettle();
        expect(find.byType(MatchDetailPage), findsOneWidget);

        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pop();
        await tester.pumpAndSettle();

        expect(find.byType(MatchesPage), findsOneWidget);
        expect(find.text(_formatDate(targetDate)), findsOneWidget);
        expect(find.text('Bayern Munich'), findsOneWidget);
        expect(repository.requestedDates, hasLength(2));
      },
    );

    testWidgets(
      'Escenario 4: omite por completo jornada y estadio cuando son nulos o vacíos sin dejar espacios',
      (WidgetTester tester) async {
        final friendlyWithoutRoundOrVenue = MatchEntity(
          id: 'friendly-1',
          leagueName: 'Amistosos Internacionales',
          countryName: 'Mundo',
          homeTeam: 'Colombia',
          awayTeam: 'Brasil',
          homeScore: 1,
          awayScore: 1,
          status: 'FT',
          startTimeUtc: DateTime.utc(2026, 12, 10, 22, 0),
          round: null,
          venue: '   ',
        );

        final repository = _TrackingMatchesRepository(
          onGetMatchesByDate: (_) async => const <MatchEntity>[],
          onGetMatchDetail: (_) async => friendlyWithoutRoundOrVenue,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MatchDetailPage(
              matchId: 'friendly-1',
              getMatchDetail: GetMatchDetail(repository),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Colombia'), findsOneWidget);
        expect(find.text('Brasil'), findsOneWidget);
        expect(find.text('Amistosos Internacionales'), findsOneWidget);
        expect(find.text('Mundo'), findsOneWidget);
        expect(find.byKey(const Key('match_detail_round')), findsNothing);
        expect(find.text('Jornada'), findsNothing);
        expect(find.byKey(const Key('match_detail_venue')), findsNothing);
        expect(find.text('Estadio'), findsNothing);
        // 4 filas visibles (Liga, País, Fecha, Hora local) => exactamente 3 divisores.
        expect(find.byType(Divider), findsNWidgets(3));
      },
    );

    testWidgets(
      'Muestra error amigable ante AppException y permite reintentar',
      (WidgetTester tester) async {
        var attempts = 0;
        final recoveredMatch = MatchEntity(
          id: 'retry-1',
          leagueName: 'Champions League',
          countryName: 'Europe',
          homeTeam: 'Liverpool',
          awayTeam: 'Juventus',
          homeScore: 2,
          awayScore: 0,
          status: 'FT',
          startTimeUtc: DateTime.utc(2026, 12, 10, 20, 0),
          round: '',
          venue: 'Anfield',
        );

        final repository = _TrackingMatchesRepository(
          onGetMatchesByDate: (_) async => const <MatchEntity>[],
          onGetMatchDetail: (_) async {
            attempts++;
            if (attempts == 1) {
              throw const ServerException(
                statusCode: 404,
                userMessage: 'No se encontró la información solicitada.',
                technicalDetail: 'HTTP 404',
              );
            }
            return recoveredMatch;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MatchDetailPage(
              matchId: 'retry-1',
              getMatchDetail: GetMatchDetail(repository),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('No se encontró la información solicitada.'),
          findsOneWidget,
        );

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(attempts, 2);
        expect(find.text('Liverpool'), findsOneWidget);
        expect(find.text('Anfield'), findsOneWidget);
        expect(find.byKey(const Key('match_detail_round')), findsNothing);
      },
    );
  });
}
