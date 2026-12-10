import 'dart:ui' show FontFeature;

import 'package:flutter_test/flutter_test.dart';
import 'package:football_matches_app/core/theme/app_theme.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/repositories/matches_repository.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_match_detail.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_matches_by_date.dart';
import 'package:football_matches_app/features/matches/presentation/pages/match_detail_page.dart';
import 'package:football_matches_app/features/matches/presentation/pages/matches_page.dart';
import 'package:material_ui/material_ui.dart';

class _StressRepository implements MatchesRepository {
  _StressRepository({
    required this.matches,
    required this.detailMatch,
  });

  final List<MatchEntity> matches;
  final MatchEntity detailMatch;

  @override
  Future<List<MatchEntity>> getMatchesByDate(DateTime date) async => matches;

  @override
  Future<MatchEntity> getMatchDetail(String matchId) async => detailMatch;
}

void main() {
  group('Matchday Broadcast Theme & break-ui Stress Tests', () {
    final worstCaseMatches = <MatchEntity>[
      MatchEntity(
        id: 'stress-1',
        leagueName:
            'Campeonato Internacional de Clubes de Primera División Profesional',
        countryName: 'Confederación Internacional de Fútbol',
        homeTeam: 'Borussia Verein für Leibesübungen 1900 e.V. Mönchengladbach',
        awayTeam: 'Real Club Deportivo de La Coruña Sociedad Anónima Deportiva',
        homeScore: 12,
        awayScore: 11,
        status: 'LIVE',
        startTimeUtc: DateTime.utc(2026, 12, 10, 20, 45),
        round: 'Fase Eliminatoria Internacional - Jornada Extraordinaria 38',
        venue:
            'Estadio Monumental Antonio Vespucio Liberti de la Ciudad Autónoma',
      ),
      MatchEntity(
        id: 'stress-2',
        leagueName:
            'Campeonato Internacional de Clubes de Primera División Profesional',
        countryName: '',
        homeTeam: 'A',
        awayTeam: 'Asociación Atlética Argentinos Juniors de La Paternal',
        homeScore: null,
        awayScore: null,
        status: 'POSTPONED',
        startTimeUtc: null,
        hasStartTime: false,
        round: null,
        venue: null,
      ),
      MatchEntity(
        id: 'stress-3',
        leagueName: 'L',
        countryName: '',
        homeTeam: 'Olympique Lyonnais',
        awayTeam: 'Wolverhampton Wanderers FC',
        homeScore: 0,
        awayScore: 0,
        status: 'FT',
        startTimeUtc: DateTime.utc(2026, 12, 10, 15, 0),
      ),
    ];

    testWidgets(
      'MatchesPage resiste pantalla estrecha (320px), nombres compuestos, marcadores de 2 dígitos y campos nulos sin overflow ni desalineación del eje central',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = _StressRepository(
          matches: worstCaseMatches,
          detailMatch: worstCaseMatches.first,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: MatchesPage(
              getMatchesByDate: GetMatchesByDate(repo),
              getMatchDetail: GetMatchDetail(repo),
              initialDate: DateTime(2026, 12, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('12 - 11'), findsOneWidget);
        expect(find.text('vs'), findsOneWidget);
        expect(find.text('--:--'), findsOneWidget);

        // Verifica que el eje central (marcador / 'vs') permanezca centrado
        // horizontalmente incluso con nombres asimétricos ('A' vs nombre largo).
        final scoreCenterX = tester.getCenter(find.text('12 - 11')).dx;
        final vsCenterX = tester.getCenter(find.text('vs')).dx;
        expect((scoreCenterX - 160.0).abs(), lessThanOrEqualTo(2.0));
        expect((vsCenterX - 160.0).abs(), lessThanOrEqualTo(2.0));

        // Verifica tabularFigures en el marcador.
        final scoreText = tester.widget<Text>(find.text('12 - 11'));
        expect(
          scoreText.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
        // LIVE usa texto Abyss (#00264A) sobre fondo Volt (#00FA00) (WCAG AAA).
        expect(scoreText.style?.color, AppColors.abyss);
      },
    );

    testWidgets(
      'MatchDetailPage resiste pantalla estrecha (320px), texto escalado (1.5x), nombres largos y marcador de 2 dígitos sin overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = _StressRepository(
          matches: worstCaseMatches,
          detailMatch: worstCaseMatches.first,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            builder: (BuildContext context, Widget? child) {
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.5),
                ),
                child: child!,
              );
            },
            home: MatchDetailPage(
              matchId: worstCaseMatches.first.id,
              getMatchDetail: GetMatchDetail(repo),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('12 - 11'), findsOneWidget);
        expect(find.byType(Hero), findsNWidgets(3));

        final scoreText = tester.widget<Text>(find.text('12 - 11'));
        expect(
          scoreText.style?.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
        expect(scoreText.style?.color, AppColors.abyss);
      },
    );

    testWidgets(
      'DatePicker aplica el tema Abyss / Cyber / Volt y mantiene contraste WCAG AAA en la fecha seleccionada',
      (WidgetTester tester) async {
        final repo = _StressRepository(
          matches: const <MatchEntity>[],
          detailMatch: worstCaseMatches.first,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: MatchesPage(
              getMatchesByDate: GetMatchesByDate(repo),
              getMatchDetail: GetMatchDetail(repo),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('date_selector_button')));
        await tester.pumpAndSettle();

        expect(find.byType(DatePickerDialog), findsOneWidget);
        final dialogContext = tester.element(find.byType(DatePickerDialog));
        final datePickerTheme = Theme.of(dialogContext).datePickerTheme;
        expect(datePickerTheme.backgroundColor, AppColors.abyss);
        expect(
          datePickerTheme.dayBackgroundColor?.resolve(<WidgetState>{
            WidgetState.selected,
          }),
          AppColors.volt,
        );
        expect(
          datePickerTheme.dayForegroundColor?.resolve(<WidgetState>{
            WidgetState.selected,
          }),
          AppColors.abyss,
        );

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
