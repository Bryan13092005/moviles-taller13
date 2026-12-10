import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/repositories/matches_repository.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_matches_by_date.dart';
import 'package:football_matches_app/features/matches/presentation/pages/matches_page.dart';
import 'package:material_ui/material_ui.dart';

class _TrackingMatchesRepository implements MatchesRepository {
  _TrackingMatchesRepository(this._handler);

  final Future<List<MatchEntity>> Function(DateTime date) _handler;
  final List<DateTime> requestedDates = <DateTime>[];

  @override
  Future<List<MatchEntity>> getMatchesByDate(DateTime date) {
    requestedDates.add(date);
    return _handler(date);
  }

  @override
  Future<MatchEntity> getMatchDetail(String matchId) {
    throw UnimplementedError('getMatchDetail no requerido en pruebas de HU-02');
  }
}

String _formatDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Elige un día distinto al actual dentro del mismo mes y dentro del rango ±30 días.
DateTime _pickAnotherDayInCurrentMonth(DateTime today) {
  if (today.day > 1) {
    return DateTime(today.year, today.month, today.day - 1);
  }
  return DateTime(today.year, today.month, today.day + 1);
}

void main() {
  group('MatchesPage (Presentation - HU-02 DatePicker)', () {
    testWidgets(
      'Escenario 1: al confirmar una fecha con partidos actualiza estado, consulta la API y agrupa por liga',
      (WidgetTester tester) async {
        final today = DateUtils.dateOnly(DateTime.now());
        final targetDate = _pickAnotherDayInCurrentMonth(today);
        final secondRequestCompleter = Completer<List<MatchEntity>>();

        final initialMatch = MatchEntity(
          id: '1',
          leagueName: 'Premier League',
          countryName: 'England',
          homeTeam: 'Arsenal',
          awayTeam: 'Chelsea',
          homeScore: 1,
          awayScore: 0,
          status: 'FT',
          startTimeUtc: DateTime.utc(today.year, today.month, today.day, 15, 0),
        );

        final targetMatches = <MatchEntity>[
          MatchEntity(
            id: '2',
            leagueName: 'La Liga',
            countryName: 'Spain',
            homeTeam: 'Real Madrid',
            awayTeam: 'Barcelona',
            homeScore: 2,
            awayScore: 2,
            status: 'LIVE',
            startTimeUtc: DateTime.utc(
              targetDate.year,
              targetDate.month,
              targetDate.day,
              19,
              0,
            ),
          ),
          MatchEntity(
            id: '3',
            leagueName: 'Serie A',
            countryName: 'Italy',
            homeTeam: 'Inter',
            awayTeam: 'Milan',
            status: 'NS',
            startTimeUtc: DateTime.utc(
              targetDate.year,
              targetDate.month,
              targetDate.day,
              20,
              45,
            ),
          ),
        ];

        final repository = _TrackingMatchesRepository((DateTime date) {
          if (DateUtils.isSameDay(date, today)) {
            return Future<List<MatchEntity>>.value(<MatchEntity>[initialMatch]);
          }
          return secondRequestCompleter.future;
        });

        await tester.pumpWidget(
          MaterialApp(
            home: MatchesPage(
              getMatchesByDate: GetMatchesByDate(repository),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(_formatDate(today)), findsOneWidget);
        expect(find.text('Arsenal'), findsOneWidget);
        expect(repository.requestedDates, hasLength(1));

        // Abre el DatePicker desde el selector de fecha en el AppBar.
        await tester.tap(find.byKey(const Key('date_selector_button')));
        await tester.pumpAndSettle();

        // Selecciona targetDate (en el mes visible actual) y confirma.
        await tester.tap(find.text('${targetDate.day}'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pump();

        // Muestra estado de carga mientras resuelve la nueva consulta.
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text(_formatDate(targetDate)), findsOneWidget);
        expect(repository.requestedDates, hasLength(2));
        expect(
          DateUtils.isSameDay(repository.requestedDates.last, targetDate),
          isTrue,
        );

        secondRequestCompleter.complete(targetMatches);
        await tester.pumpAndSettle();

        expect(find.text('La Liga'), findsOneWidget);
        expect(find.text('Serie A'), findsOneWidget);
        expect(find.text('Real Madrid'), findsOneWidget);
        expect(find.text('Barcelona'), findsOneWidget);
        expect(find.text('2 - 2'), findsOneWidget);
        expect(find.text('Inter'), findsOneWidget);
        expect(find.text('Milan'), findsOneWidget);
        expect(find.text('vs'), findsOneWidget);
        expect(find.text('Arsenal'), findsNothing);
      },
    );

    testWidgets(
      'Escenario 2: al confirmar una fecha sin partidos muestra el mensaje exacto de HU-02',
      (WidgetTester tester) async {
        final today = DateUtils.dateOnly(DateTime.now());
        final emptyDate = _pickAnotherDayInCurrentMonth(today);

        final todayMatch = MatchEntity(
          id: '10',
          leagueName: 'Bundesliga',
          countryName: 'Germany',
          homeTeam: 'Bayern',
          awayTeam: 'Dortmund',
          status: 'NS',
          startTimeUtc: DateTime.utc(today.year, today.month, today.day, 18, 0),
        );

        final repository = _TrackingMatchesRepository((DateTime date) async {
          if (DateUtils.isSameDay(date, today)) {
            return <MatchEntity>[todayMatch];
          }
          return const <MatchEntity>[];
        });

        await tester.pumpWidget(
          MaterialApp(
            home: MatchesPage(
              getMatchesByDate: GetMatchesByDate(repository),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bayern'), findsOneWidget);

        await tester.tap(find.byKey(const Key('date_selector_button')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('${emptyDate.day}'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(repository.requestedDates, hasLength(2));
        expect(
          DateUtils.isSameDay(repository.requestedDates.last, emptyDate),
          isTrue,
        );
        expect(find.text(_formatDate(emptyDate)), findsOneWidget);
        expect(
          find.text('No hay Partidos Programados en esta fecha'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Escenario 3: limita el DatePicker a ±30 días desde hoy y posiciona initialDate en la fecha mostrada',
      (WidgetTester tester) async {
        final today = DateUtils.dateOnly(DateTime.now());
        final expectedFirstDate = DateUtils.dateOnly(
          today.subtract(const Duration(days: 30)),
        );
        final expectedLastDate = DateUtils.dateOnly(
          today.add(const Duration(days: 30)),
        );
        final anotherValidDate = _pickAnotherDayInCurrentMonth(today);

        final repository = _TrackingMatchesRepository(
          (_) async => const <MatchEntity>[],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MatchesPage(
              getMatchesByDate: GetMatchesByDate(repository),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Primera apertura: initialDate = hoy, rango = [hoy - 30, hoy + 30].
        await tester.tap(find.byKey(const Key('date_selector_button')));
        await tester.pumpAndSettle();

        final firstDialog = tester.widget<DatePickerDialog>(
          find.byType(DatePickerDialog),
        );
        expect(DateUtils.isSameDay(firstDialog.firstDate, expectedFirstDate), isTrue);
        expect(DateUtils.isSameDay(firstDialog.lastDate, expectedLastDate), isTrue);
        expect(DateUtils.isSameDay(firstDialog.initialDate, today), isTrue);
        expect(
          !today.isBefore(firstDialog.firstDate) &&
              !today.isAfter(firstDialog.lastDate),
          isTrue,
        );

        // Selecciona otra fecha válida y confirma.
        await tester.tap(find.text('${anotherValidDate.day}'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        // Segunda apertura: initialDate debe corresponder a la fecha mostrada actualmente.
        await tester.tap(find.byKey(const Key('date_selector_button')));
        await tester.pumpAndSettle();

        final secondDialog = tester.widget<DatePickerDialog>(
          find.byType(DatePickerDialog),
        );
        expect(
          DateUtils.isSameDay(secondDialog.initialDate, anotherValidDate),
          isTrue,
        );
        expect(
          DateUtils.isSameDay(secondDialog.firstDate, expectedFirstDate),
          isTrue,
        );
        expect(
          DateUtils.isSameDay(secondDialog.lastDate, expectedLastDate),
          isTrue,
        );

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Escenario 4: al cancelar el DatePicker no consulta la API y mantiene la fecha y partidos actuales',
      (WidgetTester tester) async {
        final today = DateUtils.dateOnly(DateTime.now());
        final initialMatch = MatchEntity(
          id: '20',
          leagueName: 'Ligue 1',
          countryName: 'France',
          homeTeam: 'PSG',
          awayTeam: 'Marseille',
          homeScore: 3,
          awayScore: 1,
          status: 'FT',
          startTimeUtc: DateTime.utc(today.year, today.month, today.day, 20, 0),
        );

        final repository = _TrackingMatchesRepository(
          (_) async => <MatchEntity>[initialMatch],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MatchesPage(
              getMatchesByDate: GetMatchesByDate(repository),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(repository.requestedDates, hasLength(1));
        expect(find.text(_formatDate(today)), findsOneWidget);
        expect(find.text('PSG'), findsOneWidget);

        // Abre y cancela el DatePicker sin confirmar.
        await tester.tap(find.byKey(const Key('date_selector_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(repository.requestedDates, hasLength(1));
        expect(find.text(_formatDate(today)), findsOneWidget);
        expect(find.text('PSG'), findsOneWidget);
        expect(find.text('3 - 1'), findsOneWidget);
      },
    );

    testWidgets(
      'Muestra error amigable cuando falla la consulta de la fecha seleccionada y permite reintentar',
      (WidgetTester tester) async {
        final today = DateUtils.dateOnly(DateTime.now());
        final targetDate = _pickAnotherDayInCurrentMonth(today);
        var targetAttempts = 0;

        final repository = _TrackingMatchesRepository((DateTime date) async {
          if (DateUtils.isSameDay(date, today)) {
            return const <MatchEntity>[];
          }
          targetAttempts++;
          if (targetAttempts == 1) {
            throw const ServerException(
              statusCode: 500,
              userMessage: 'Servicio no disponible temporalmente',
              technicalDetail: 'HTTP 500',
            );
          }
          return const <MatchEntity>[];
        });

        await tester.pumpWidget(
          MaterialApp(
            home: MatchesPage(
              getMatchesByDate: GetMatchesByDate(repository),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('date_selector_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('${targetDate.day}'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(find.text('Servicio no disponible temporalmente'), findsOneWidget);

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(targetAttempts, 2);
        expect(
          find.text('No hay Partidos Programados en esta fecha'),
          findsOneWidget,
        );
      },
    );
  });
}
