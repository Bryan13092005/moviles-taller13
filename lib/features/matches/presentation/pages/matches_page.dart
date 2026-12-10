import 'package:football_matches_app/core/errors/exceptions.dart';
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
    );

    if (!mounted || pickedDate == null) {
      return;
    }

    setState(() {
      _selectedDate = pickedDate;
      _hasSelectedCustomDate = true;
      _matchesFuture = _fetchMatches(pickedDate);
    });
  }

  void _reloadMatches() {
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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final formattedDate = _formatDate(_selectedDate);
    final emptyMessage = _hasSelectedCustomDate
        ? _selectedDateEmptyMatchesMessage
        : _initialEmptyMatchesMessage;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Football Matches'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Tooltip(
              message: 'Seleccionar fecha',
              child: TextButton.icon(
                key: const Key('date_selector_button'),
                onPressed: _selectDate,
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(
                  formattedDate,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  backgroundColor: colorScheme.primaryContainer.withValues(
                    alpha: 0.45,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<List<MatchEntity>>(
        future: _matchesFuture,
        builder: (
          BuildContext context,
          AsyncSnapshot<List<MatchEntity>> snapshot,
        ) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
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
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  emptyMessage,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final groupedMatches = _groupByLeague(matches);
          final entries = groupedMatches.entries.toList(growable: false);

          return RefreshIndicator(
            onRefresh: _onRefresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 8, bottom: 24),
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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          child: Row(
            children: <Widget>[
              if (leagueLogo != null)
                TeamLogo(
                  logoUrl: leagueLogo,
                  teamName: leagueName,
                  size: 28,
                  fallbackIcon: Icons.emoji_events_outlined,
                )
              else
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      leagueName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (countryName.isNotEmpty)
                      Text(
                        countryName,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${matches.length} ${matches.length == 1 ? 'partido' : 'partidos'}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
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

class _ErrorStateView extends StatelessWidget {
  const _ErrorStateView({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.error_outline,
              size: 48,
              color: colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
