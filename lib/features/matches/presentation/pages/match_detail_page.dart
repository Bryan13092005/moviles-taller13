import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/core/network/dio_client.dart';
import 'package:football_matches_app/features/matches/data/datasources/matches_remote_datasource.dart';
import 'package:football_matches_app/features/matches/data/repositories/matches_repository_impl.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_match_detail.dart';
import 'package:football_matches_app/features/matches/presentation/widgets/team_logo.dart';
import 'package:material_ui/material_ui.dart';

/// Pantalla de detalle completo de un partido (`GET /matches/{match_id}`).
///
/// Recibe [matchId] por constructor y gestiona su propia petición asíncrona
/// mediante un [FutureBuilder] independiente vinculado a [GetMatchDetail].
class MatchDetailPage extends StatefulWidget {
  const MatchDetailPage({
    super.key,
    required this.matchId,
    this.getMatchDetail,
    this.fallbackHomeTeamLogo,
    this.fallbackAwayTeamLogo,
    this.fallbackLeagueLogo,
  });

  /// Identificador único del partido a consultar.
  final String matchId;

  /// Caso de uso opcional inyectado; si se omite, se instancia la cadena
  /// estándar respaldada por [DioClient].
  final GetMatchDetail? getMatchDetail;

  /// URLs de respaldo provenientes del listado por si el detalle omite o
  /// reporta una ruta de escudo inválida.
  final String? fallbackHomeTeamLogo;
  final String? fallbackAwayTeamLogo;
  final String? fallbackLeagueLogo;

  @override
  State<MatchDetailPage> createState() => _MatchDetailPageState();
}

class _MatchDetailPageState extends State<MatchDetailPage> {
  late final GetMatchDetail _getMatchDetail;
  late Future<MatchEntity> _matchDetailFuture;

  @override
  void initState() {
    super.initState();
    _getMatchDetail =
        widget.getMatchDetail ??
        GetMatchDetail(
          MatchesRepositoryImpl(
            MatchesRemoteDatasourceImpl(DioClient()),
          ),
        );
    _matchDetailFuture = _fetchMatchDetail();
  }

  Future<MatchEntity> _fetchMatchDetail() {
    final future = _getMatchDetail(widget.matchId);
    // Evita que errores inmediatos (microtask) se reporten como no capturados
    // antes de que FutureBuilder se suscriba; el error sigue intacto en future.
    future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return future;
  }

  void _reloadMatchDetail() {
    setState(() {
      _matchDetailFuture = _fetchMatchDetail();
    });
  }

  Future<void> _onRefresh() async {
    final future = _fetchMatchDetail();
    setState(() {
      _matchDetailFuture = future;
    });
    try {
      await future;
    } catch (_) {
      // El estado de error se renderiza en el FutureBuilder.
    }
  }

  String _extractErrorMessage(Object? error) {
    if (error is AppException) {
      return error.userMessage;
    }
    return 'No se pudo cargar el detalle del partido. Verifica tu conexión e intenta nuevamente.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle del partido'),
      ),
      body: FutureBuilder<MatchEntity>(
        future: _matchDetailFuture,
        builder: (
          BuildContext context,
          AsyncSnapshot<MatchEntity> snapshot,
        ) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return _DetailErrorView(
              message: _extractErrorMessage(snapshot.error),
              onRetry: _reloadMatchDetail,
            );
          }

          final match = snapshot.data;
          if (match == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'No se encontró información para este partido.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _onRefresh,
            child: _MatchDetailContent(
              match: match,
              fallbackHomeTeamLogo: widget.fallbackHomeTeamLogo,
              fallbackAwayTeamLogo: widget.fallbackAwayTeamLogo,
              fallbackLeagueLogo: widget.fallbackLeagueLogo,
            ),
          );
        },
      ),
    );
  }
}

class _MatchDetailContent extends StatelessWidget {
  const _MatchDetailContent({
    required this.match,
    this.fallbackHomeTeamLogo,
    this.fallbackAwayTeamLogo,
    this.fallbackLeagueLogo,
  });

  final MatchEntity match;
  final String? fallbackHomeTeamLogo;
  final String? fallbackAwayTeamLogo;
  final String? fallbackLeagueLogo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasStarted = match.hasStarted;
    final countryName = match.countryName.trim();
    final round = match.round?.trim();
    final venue = match.venue?.trim();
    final effectiveLeagueLogo = match.leagueLogo ?? fallbackLeagueLogo;

    final infoRows = <Widget>[
      _DetailInfoRow(
        key: const Key('match_detail_league'),
        icon: Icons.emoji_events_outlined,
        leading: effectiveLeagueLogo != null
            ? TeamLogo(
                key: const Key('match_detail_league_logo'),
                logoUrl: effectiveLeagueLogo,
                fallbackLogoUrl: fallbackLeagueLogo,
                teamName: match.leagueName,
                size: 24,
                fallbackIcon: Icons.emoji_events_outlined,
              )
            : null,
        label: 'Liga',
        value: match.leagueName,
      ),
      if (countryName.isNotEmpty)
        _DetailInfoRow(
          key: const Key('match_detail_country'),
          icon: Icons.public_outlined,
          label: 'País',
          value: countryName,
        ),
      if (round != null && round.isNotEmpty)
        _DetailInfoRow(
          key: const Key('match_detail_round'),
          icon: Icons.format_list_numbered_outlined,
          label: 'Jornada',
          value: round,
        ),
      if (venue != null && venue.isNotEmpty)
        _DetailInfoRow(
          key: const Key('match_detail_venue'),
          icon: Icons.stadium_outlined,
          label: 'Estadio',
          value: venue,
        ),
      _DetailInfoRow(
        key: const Key('match_detail_date'),
        icon: Icons.calendar_today_outlined,
        label: 'Fecha',
        value: match.formattedLocalDate,
      ),
      _DetailInfoRow(
        key: const Key('match_detail_time'),
        icon: Icons.schedule_outlined,
        label: 'Hora local',
        value: match.formattedLocalTime,
      ),
    ];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (match.status.trim().isNotEmpty) ...<Widget>[
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: hasStarted
                            ? colorScheme.primaryContainer
                            : colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        match.status.trim().toUpperCase(),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: hasStarted
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          TeamLogo(
                            key: const Key('match_detail_home_logo'),
                            logoUrl: match.homeTeamLogo,
                            fallbackLogoUrl: fallbackHomeTeamLogo,
                            teamName: match.homeTeam,
                            size: 56,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            match.homeTeam,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Local',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      constraints: const BoxConstraints(minWidth: 80),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: hasStarted
                            ? colorScheme.primary.withValues(alpha: 0.12)
                            : colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        match.scoreOrVs,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: hasStarted
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          TeamLogo(
                            key: const Key('match_detail_away_logo'),
                            logoUrl: match.awayTeamLogo,
                            fallbackLogoUrl: fallbackAwayTeamLogo,
                            teamName: match.awayTeam,
                            size: 56,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            match.awayTeam,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Visitante',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'Información del encuentro',
            style: theme.textTheme.titleSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Column(
            children: <Widget>[
              for (var i = 0; i < infoRows.length; i++) ...<Widget>[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                infoRows[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({
    super.key,
    required this.icon,
    this.leading,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Widget? leading;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          leading ??
              Icon(
                icon,
                size: 20,
                color: colorScheme.primary,
              ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailErrorView extends StatelessWidget {
  const _DetailErrorView({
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
