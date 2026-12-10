import 'package:flutter/services.dart';
import 'package:football_matches_app/core/theme/app_theme.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_match_detail.dart';
import 'package:football_matches_app/features/matches/presentation/pages/match_detail_page.dart';
import 'package:football_matches_app/features/matches/presentation/widgets/match_broadcast_widgets.dart';
import 'package:football_matches_app/features/matches/presentation/widgets/team_logo.dart';
import 'package:material_ui/material_ui.dart';

/// Tarjeta reutilizable que muestra la información resumida de un partido:
/// equipo local, equipo visitante, marcador o `'vs'`, y hora de inicio en hora local.
class MatchCard extends StatelessWidget {
  const MatchCard({
    super.key,
    required this.match,
    this.onTap,
    this.getMatchDetail,
  });

  /// Entidad de partido a renderizar.
  final MatchEntity match;

  /// Callback opcional al tocar la tarjeta; si se omite, navega a [MatchDetailPage].
  final VoidCallback? onTap;

  /// Caso de uso opcional reenviado a [MatchDetailPage] para reutilizar la
  /// instancia inyectada (o facilitar pruebas).
  final GetMatchDetail? getMatchDetail;

  void _handleTap(BuildContext context) {
    HapticFeedback.lightImpact();
    if (onTap != null) {
      onTap!();
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MatchDetailPage(
          matchId: match.id,
          getMatchDetail: getMatchDetail,
          fallbackHomeTeamLogo: match.homeTeamLogo,
          fallbackAwayTeamLogo: match.awayTeamLogo,
          fallbackLeagueLogo: match.leagueLogo,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLive = MatchBroadcastStyle.isLive(match);
    final homeLeading = MatchBroadcastStyle.isHomeLeading(match);
    final awayLeading = MatchBroadcastStyle.isAwayLeading(match);
    final hasWinner = homeLeading || awayLeading;

    final Color borderColor = isLive
        ? AppColors.volt.withValues(alpha: 0.65)
        : AppColors.cyber.withValues(alpha: 0.20);

    final Color homeNameColor = !hasWinner || homeLeading
        ? AppColors.pureWhite
        : AppColors.cyberIce.withValues(alpha: 0.80);
    final Color awayNameColor = !hasWinner || awayLeading
        ? AppColors.pureWhite
        : AppColors.cyberIce.withValues(alpha: 0.80);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: AppColors.abyssSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: borderColor,
          width: isLive ? 1.25 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _handleTap(context),
        splashColor: AppColors.cyber.withValues(alpha: 0.14),
        highlightColor: AppColors.abyssSurfaceHighlight.withValues(alpha: 0.30),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: AppColors.cyber,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        match.formattedLocalTime,
                        style: const TextStyle(
                          color: AppColors.cyberIce,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          fontFeatures: MatchBroadcastStyle.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                  if (match.status.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(width: 8),
                    Flexible(
                      child: MatchStatusBadge(match: match),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Container(
                height: 1,
                color: AppColors.cyber.withValues(alpha: 0.12),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            match.homeTeam,
                            textAlign: TextAlign.right,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: homeNameColor,
                              fontSize: 14,
                              fontWeight: homeLeading
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Hero(
                          tag: 'match_home_logo_${match.id}',
                          child: TeamLogo(
                            key: Key('match_card_home_logo_${match.id}'),
                            logoUrl: match.homeTeamLogo,
                            teamName: match.homeTeam,
                            size: 30,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Hero(
                    tag: 'match_score_${match.id}',
                    child: Material(
                      type: MaterialType.transparency,
                      child: MatchScoreboardPill(match: match),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: <Widget>[
                        Hero(
                          tag: 'match_away_logo_${match.id}',
                          child: TeamLogo(
                            key: Key('match_card_away_logo_${match.id}'),
                            logoUrl: match.awayTeamLogo,
                            teamName: match.awayTeam,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            match.awayTeam,
                            textAlign: TextAlign.left,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: awayNameColor,
                              fontSize: 14,
                              fontWeight: awayLeading
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              height: 1.2,
                            ),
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
    );
  }
}
