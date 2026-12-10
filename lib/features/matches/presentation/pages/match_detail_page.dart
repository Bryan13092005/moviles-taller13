import 'package:flutter/services.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/core/network/dio_client.dart';
import 'package:football_matches_app/core/theme/app_theme.dart';
import 'package:football_matches_app/features/matches/data/datasources/matches_remote_datasource.dart';
import 'package:football_matches_app/features/matches/data/repositories/matches_repository_impl.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_match_detail.dart';
import 'package:football_matches_app/features/matches/presentation/widgets/match_broadcast_widgets.dart';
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
    HapticFeedback.lightImpact();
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
      backgroundColor: AppColors.abyss,
      appBar: AppBar(
        backgroundColor: AppColors.abyss,
        foregroundColor: AppColors.pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Detalle del partido',
          style: TextStyle(
            color: AppColors.pureWhite,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppColors.cyber.withValues(alpha: 0.20),
          ),
        ),
      ),
      body: FutureBuilder<MatchEntity>(
        future: _matchDetailFuture,
        builder: (
          BuildContext context,
          AsyncSnapshot<MatchEntity> snapshot,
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
            return _DetailErrorView(
              message: _extractErrorMessage(snapshot.error),
              onRetry: _reloadMatchDetail,
            );
          }

          final match = snapshot.data;
          if (match == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 360),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 28,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.abyssSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.cyber.withValues(alpha: 0.22),
                      width: 1,
                    ),
                  ),
                  child: const Text(
                    'No se encontró información para este partido.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.cyberIce,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
            );
          }

          return RefreshIndicator(
            color: AppColors.abyss,
            backgroundColor: AppColors.volt,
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
    final isLive = MatchBroadcastStyle.isLive(match);
    final homeLeading = MatchBroadcastStyle.isHomeLeading(match);
    final awayLeading = MatchBroadcastStyle.isAwayLeading(match);
    final hasWinner = homeLeading || awayLeading;
    final countryName = match.countryName.trim();
    final round = match.round?.trim();
    final venue = match.venue?.trim();
    final effectiveLeagueLogo = match.leagueLogo ?? fallbackLeagueLogo;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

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
                size: 36,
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
        useTabularFigures: true,
      ),
      _DetailInfoRow(
        key: const Key('match_detail_time'),
        icon: Icons.schedule_outlined,
        label: 'Hora local',
        value: match.formattedLocalTime,
        useTabularFigures: true,
      ),
    ];

    final Color heroBorderColor = isLive
        ? AppColors.volt.withValues(alpha: 0.65)
        : AppColors.cyber.withValues(alpha: 0.25);

    final Widget detailsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'Información del encuentro',
            style: TextStyle(
              color: AppColors.cyber,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          color: AppColors.abyssSurface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: AppColors.cyber.withValues(alpha: 0.20),
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: <Widget>[
              for (var i = 0; i < infoRows.length; i++) ...<Widget>[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: AppColors.cyber.withValues(alpha: 0.20),
                  ),
                infoRows[i],
              ],
            ],
          ),
        ),
      ],
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: <Widget>[
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                AppColors.abyssSurfaceSecondary,
                AppColors.abyssSurface,
              ],
            ),
            border: Border.all(
              color: heroBorderColor,
              width: isLive ? 1.3 : 1,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (match.status.trim().isNotEmpty) ...<Widget>[
                Center(
                  child: MatchStatusBadge(match: match, large: true),
                ),
                const SizedBox(height: 20),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _DetailTeamColumn(
                      logoKey: const Key('match_detail_home_logo'),
                      heroTag: 'match_home_logo_${match.id}',
                      logoUrl: match.homeTeamLogo,
                      fallbackLogoUrl: fallbackHomeTeamLogo,
                      teamName: match.homeTeam,
                      roleLabel: 'Local',
                      isEmphasized: !hasWinner || homeLeading,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Hero(
                      tag: 'match_score_${match.id}',
                      child: Material(
                        type: MaterialType.transparency,
                        child: MatchScoreboardPill(
                          match: match,
                          isHero: true,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DetailTeamColumn(
                      logoKey: const Key('match_detail_away_logo'),
                      heroTag: 'match_away_logo_${match.id}',
                      logoUrl: match.awayTeamLogo,
                      fallbackLogoUrl: fallbackAwayTeamLogo,
                      teamName: match.awayTeam,
                      roleLabel: 'Visitante',
                      isEmphasized: !hasWinner || awayLeading,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (disableAnimations)
          detailsSection
        else
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: AppTheme.standardMotion,
            curve: Curves.easeOutCubic,
            builder: (BuildContext context, double value, Widget? child) {
              return Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, (1 - value) * 14),
                  child: child,
                ),
              );
            },
            child: detailsSection,
          ),
      ],
    );
  }
}

class _DetailTeamColumn extends StatelessWidget {
  const _DetailTeamColumn({
    required this.logoKey,
    required this.heroTag,
    required this.logoUrl,
    required this.fallbackLogoUrl,
    required this.teamName,
    required this.roleLabel,
    required this.isEmphasized,
  });

  final Key logoKey;
  final String heroTag;
  final String? logoUrl;
  final String? fallbackLogoUrl;
  final String teamName;
  final String roleLabel;
  final bool isEmphasized;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Hero(
          tag: heroTag,
          child: TeamLogo(
            key: logoKey,
            logoUrl: logoUrl,
            fallbackLogoUrl: fallbackLogoUrl,
            teamName: teamName,
            size: 62,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          teamName,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: isEmphasized
                ? AppColors.pureWhite
                : AppColors.cyberIce.withValues(alpha: 0.84),
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.abyssDeep.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: AppColors.cyber.withValues(alpha: 0.20),
              width: 1,
            ),
          ),
          child: Text(
            roleLabel,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(
              color: AppColors.cyberMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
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
    this.useTabularFigures = false,
  });

  final IconData icon;
  final Widget? leading;
  final String label;
  final String value;
  final bool useTabularFigures;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          leading ??
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.abyssSurfaceSecondary,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.cyber.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 18,
                  color: AppColors.cyber,
                ),
              ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.cyberMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.pureWhite,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    fontFeatures: useTabularFigures
                        ? MatchBroadcastStyle.tabularFigures
                        : null,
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
