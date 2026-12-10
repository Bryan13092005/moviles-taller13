import 'package:flutter/services.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/core/theme/app_theme.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_match_detail.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_matches_by_date.dart';
import 'package:football_matches_app/features/matches/domain/utils/league_priority.dart';
import 'package:football_matches_app/features/matches/presentation/widgets/match_card.dart';
import 'package:football_matches_app/features/matches/presentation/widgets/team_logo.dart';
import 'package:material_ui/material_ui.dart';

/// Pantalla principal (`Home`) que consulta automáticamente los partidos
/// programados para la fecha seleccionada (por defecto el día actual), permite
/// cambiar de fecha mediante `showDatePicker` (±30 días) y agrupa los partidos
/// visualmente por liga.
class MatchesPage extends StatefulWidget {
  const MatchesPage({
    super.key,
    required this.getMatchesByDate,
    this.getMatchDetail,
    this.initialDate,
  });

  /// Caso de uso para consultar partidos por fecha.
  final GetMatchesByDate getMatchesByDate;

  /// Caso de uso opcional para consultar el detalle de un partido al navegar.
  final GetMatchDetail? getMatchDetail;

  /// Fecha inicial opcional; si es `null` se utiliza la fecha actual del dispositivo.
  final DateTime? initialDate;

  @override
  State<MatchesPage> createState() => _MatchesPageState();
}

class _MatchesPageState extends State<MatchesPage> {
  static const String _initialEmptyMatchesMessage =
      'No hay partidos programados para esta fecha';
  static const String _selectedDateEmptyMatchesMessage =
      'No hay Partidos Programados en esta fecha';

  late DateTime _selectedDate;
  late Future<List<MatchEntity>> _matchesFuture;
  bool _hasSelectedCustomDate = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _matchesFuture = _fetchMatches(_selectedDate);
  }

  Future<List<MatchEntity>> _fetchMatches(DateTime date) {
    final future = widget.getMatchesByDate(date);
    // Registra un observador silencioso para evitar que errores inmediatos
    // (microtask) se reporten como no capturados antes de que FutureBuilder
    // se suscriba en el siguiente frame; future conserva su error intacto.
    future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return future;
  }

  Future<void> _selectDate() async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final firstDate = now.subtract(const Duration(days: 30));
    final lastDate = now.add(const Duration(days: 30));

    final minSelectableDate = DateUtils.dateOnly(firstDate);
    final maxSelectableDate = DateUtils.dateOnly(lastDate);
    final selectedDay = DateUtils.dateOnly(_selectedDate);
    final effectiveInitialDate = selectedDay.isBefore(minSelectableDate)
        ? minSelectableDate
        : (selectedDay.isAfter(maxSelectableDate)
            ? maxSelectableDate
            : _selectedDate);

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: effectiveInitialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: AppTheme.datePickerOverlayTheme(context),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (!mounted || pickedDate == null) {
      return;
    }

    HapticFeedback.selectionClick();
    setState(() {
      _selectedDate = pickedDate;
      _hasSelectedCustomDate = true;
      _matchesFuture = _fetchMatches(pickedDate);
    });
  }

  void _reloadMatches() {
    HapticFeedback.lightImpact();
    setState(() {
      _matchesFuture = _fetchMatches(_selectedDate);
    });
  }

  Future<void> _onRefresh() async {
    final future = _fetchMatches(_selectedDate);
    setState(() {
      _matchesFuture = future;
    });
    try {
      await future;
    } catch (_) {
      // El estado de error se maneja y presenta en el FutureBuilder.
    }
  }

  /// Agrupa los partidos por `leagueName`, ordena cronológicamente dentro de
  /// cada grupo y prioriza arriba las competiciones más importantes.
  Map<String, List<MatchEntity>> _groupByLeague(List<MatchEntity> matches) {
    final grouped = <String, List<MatchEntity>>{};
    for (final match in matches) {
      final leagueKey = match.leagueName.trim().isEmpty
          ? 'Liga sin especificar'
          : match.leagueName.trim();
      grouped.putIfAbsent(leagueKey, () => <MatchEntity>[]).add(match);
    }

    for (final leagueMatches in grouped.values) {
      leagueMatches.sort((MatchEntity a, MatchEntity b) {
        final aTime = a.startTimeUtc;
        final bTime = b.startTimeUtc;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;
        return aTime.compareTo(bTime);
      });
    }

    final sortedEntries = grouped.entries.toList(growable: false)
      ..sort(
        (
          MapEntry<String, List<MatchEntity>> a,
          MapEntry<String, List<MatchEntity>> b,
        ) => LeaguePriority.compare(
          leagueA: a.key,
          countryA: a.value.first.countryName,
          leagueB: b.key,
          countryB: b.value.first.countryName,
        ),
      );

    return Map<String, List<MatchEntity>>.fromEntries(sortedEntries);
  }

  String _extractErrorMessage(Object? error) {
    if (error is AppException) {
      return error.userMessage;
    }
    return 'No se pudieron cargar los partidos. Verifica tu conexión e intenta nuevamente.';
  }

  String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  @override
  Widget build(BuildContext context) {
    final formattedDate = _formatDate(_selectedDate);
    final emptyMessage = _hasSelectedCustomDate
        ? _selectedDateEmptyMatchesMessage
        : _initialEmptyMatchesMessage;

    return Scaffold(
      backgroundColor: AppColors.abyss,
      appBar: AppBar(
        backgroundColor: AppColors.abyss,
        foregroundColor: AppColors.pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 16,
        title: Row(
          children: <Widget>[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.abyssSurfaceSecondary,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: AppColors.cyber.withValues(alpha: 0.45),
                  width: 1,
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.sports_soccer_rounded,
                size: 17,
                color: AppColors.cyber,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Text(
                'Football Matches',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.pureWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Tooltip(
              message: 'Seleccionar fecha',
              child: _DateSelectorPill(
                formattedDate: formattedDate,
                isCustomDate: _hasSelectedCustomDate,
                onPressed: _selectDate,
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppColors.cyber.withValues(alpha: 0.20),
          ),
        ),
      ),
      body: FutureBuilder<List<MatchEntity>>(
        future: _matchesFuture,
        builder: (
          BuildContext context,
          AsyncSnapshot<List<MatchEntity>> snapshot,
        ) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppColors.volt,
                backgroundColor: AppColors.abyssSurfaceSecondary,
                strokeWidth: 3,
              ),
            );
          }

          if (snapshot.hasError) {
            return _ErrorStateView(
              message: _extractErrorMessage(snapshot.error),
              onRetry: _reloadMatches,
            );
          }

          final matches = snapshot.data ?? const <MatchEntity>[];
          if (matches.isEmpty) {
            return _EmptyMatchesView(message: emptyMessage);
          }

          final groupedMatches = _groupByLeague(matches);
          final entries = groupedMatches.entries.toList(growable: false);

          return RefreshIndicator(
            color: AppColors.abyss,
            backgroundColor: AppColors.volt,
            onRefresh: _onRefresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 10, bottom: 28),
              itemCount: entries.length,
              itemBuilder: (BuildContext context, int index) {
                final entry = entries[index];
                final leagueMatches = entry.value;
                final countryName = leagueMatches.first.countryName.trim();
                final leagueLogo = leagueMatches
                    .map((MatchEntity m) => m.leagueLogo)
                    .firstWhere(
                      (String? url) => url != null && url.trim().isNotEmpty,
                      orElse: () => null,
                    );

                return _LeagueMatchesSection(
                  leagueName: entry.key,
                  countryName: countryName,
                  leagueLogo: leagueLogo,
                  matches: leagueMatches,
                  getMatchDetail: widget.getMatchDetail,
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _DateSelectorPill extends StatelessWidget {
  const _DateSelectorPill({
    required this.formattedDate,
    required this.isCustomDate,
    required this.onPressed,
  });

  final String formattedDate;
  final bool isCustomDate;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      key: const Key('date_selector_button'),
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.cyberIce,
        backgroundColor: AppColors.abyssSurface,
        minimumSize: const Size(44, 40),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isCustomDate
                ? AppColors.volt.withValues(alpha: 0.75)
                : AppColors.cyber.withValues(alpha: 0.55),
            width: 1.2,
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.calendar_today_rounded,
            size: 15,
            color: isCustomDate ? AppColors.volt : AppColors.cyber,
          ),
          const SizedBox(width: 7),
          Text(
            formattedDate,
            style: const TextStyle(
              color: AppColors.pureWhite,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              fontFeatures: MatchBroadcastStyle.tabularFigures,
            ),
          ),
          const SizedBox(width: 3),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: AppColors.cyber,
          ),
        ],
      ),
    );
  }
}

class _LeagueMatchesSection extends StatelessWidget {
  const _LeagueMatchesSection({
    required this.leagueName,
    required this.countryName,
    this.leagueLogo,
    required this.matches,
    this.getMatchDetail,
  });

  final String leagueName;
  final String countryName;
  final String? leagueLogo;
  final List<MatchEntity> matches;
  final GetMatchDetail? getMatchDetail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (leagueLogo != null)
                TeamLogo(
                  logoUrl: leagueLogo,
                  teamName: leagueName,
                  size: 30,
                  fallbackIcon: Icons.emoji_events_outlined,
                )
              else
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.abyssSurfaceSecondary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.cyber.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.emoji_events_outlined,
                    size: 16,
                    color: AppColors.cyber,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      leagueName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.pureWhite,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        height: 1.2,
                      ),
                    ),
                    if (countryName.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        countryName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.cyberMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.abyssSurfaceSecondary,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.cyber.withValues(alpha: 0.25),
                    width: 1,
                  ),
                ),
                child: Text(
                  '${matches.length} ${matches.length == 1 ? 'partido' : 'partidos'}',
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    color: AppColors.cyberIce,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: MatchBroadcastStyle.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final match in matches)
          MatchCard(
            match: match,
            getMatchDetail: getMatchDetail,
          ),
      ],
    );
  }
}

class _EmptyMatchesView extends StatelessWidget {
  const _EmptyMatchesView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: BoxDecoration(
            color: AppColors.abyssSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.cyber.withValues(alpha: 0.22),
              width: 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.abyssSurfaceSecondary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.cyber.withValues(alpha: 0.35),
                    width: 1.2,
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.sports_soccer_outlined,
                  size: 28,
                  color: AppColors.cyber,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.cyberIce,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorStateView extends StatelessWidget {
  const _ErrorStateView({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: BoxDecoration(
            color: AppColors.abyssSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.cyber.withValues(alpha: 0.30),
              width: 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.abyssSurfaceSecondary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.cyber.withValues(alpha: 0.45),
                    width: 1.2,
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.error_outline_rounded,
                  size: 28,
                  color: AppColors.cyber,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.cyberIce,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onRetry,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.volt,
                  foregroundColor: AppColors.abyss,
                  minimumSize: const Size(156, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 19),
                label: const Text(
                  'Reintentar',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
