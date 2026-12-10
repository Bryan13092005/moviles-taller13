import 'package:football_matches_app/core/theme/app_theme.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:material_ui/material_ui.dart';

/// Badge geométrico de estado del partido con jerarquía Matchday Broadcast:
/// - **EN VIVO** (`isLive`): fondo **Volt (`#00FA00`)** + texto e indicador **Abyss (`#00264A`)** (WCAG AAA).
/// - **Finalizado** (`hasStarted && !isLive`): superficie derivada + borde sutil **Cyber (`#76F6FD`)**.
/// - **Próximo / Programado** (`!hasStarted`): fondo profundo + acento **Cyber (`#76F6FD`)**.
class MatchStatusBadge extends StatelessWidget {
  const MatchStatusBadge({
    super.key,
    required this.match,
    this.large = false,
  });

  final MatchEntity match;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final trimmedStatus = match.status.trim();
    if (trimmedStatus.isEmpty) {
      return const SizedBox.shrink();
    }

    final isLive = MatchBroadcastStyle.isLive(match);
    final isFinished = MatchBroadcastStyle.isFinished(match);

    final Color backgroundColor;
    final Color foregroundColor;
    final Border? border;

    if (isLive) {
      backgroundColor = AppColors.volt;
      foregroundColor = AppColors.abyss;
      border = null;
    } else if (isFinished) {
      backgroundColor = AppColors.abyssSurfaceSecondary;
      foregroundColor = AppColors.cyberIce;
      border = Border.all(
        color: AppColors.cyber.withValues(alpha: 0.32),
        width: 1,
      );
    } else {
      backgroundColor = AppColors.abyssDeep;
      foregroundColor = AppColors.cyber;
      border = Border.all(
        color: AppColors.cyber.withValues(alpha: 0.45),
        width: 1,
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 9,
        vertical: large ? 5 : 3,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: border,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (isLive) ...<Widget>[
            Container(
              width: large ? 7 : 6,
              height: large ? 7 : 6,
              decoration: const BoxDecoration(
                color: AppColors.abyss,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: large ? 6 : 5),
          ],
          Flexible(
            child: Text(
              trimmedStatus.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: TextStyle(
                color: foregroundColor,
                fontSize: large ? 12 : 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bloque central protagonista de marcador televisivo o indicador `'vs'`.
///
/// Preserva exactamente el texto proveniente de [MatchEntity.scoreOrVs] y aplica
/// siempre `FontFeature.tabularFigures()` para alineación exacta de cifras.
class MatchScoreboardPill extends StatelessWidget {
  const MatchScoreboardPill({
    super.key,
    required this.match,
    this.isHero = false,
  });

  final MatchEntity match;
  final bool isHero;

  @override
  Widget build(BuildContext context) {
    final hasStarted = match.hasStarted;
    final isLive = MatchBroadcastStyle.isLive(match);

    final Color backgroundColor;
    final Color textColor;
    final Border? border;

    if (!hasStarted) {
      backgroundColor = AppColors.abyssDeep;
      textColor = AppColors.cyber;
      border = Border.all(
        color: AppColors.cyber.withValues(alpha: 0.75),
        width: isHero ? 1.4 : 1.2,
      );
    } else if (isLive) {
      backgroundColor = AppColors.volt;
      textColor = AppColors.abyss;
      border = null;
    } else {
      backgroundColor = AppColors.abyssDeep;
      textColor = AppColors.pureWhite;
      border = Border.all(
        color: AppColors.cyber.withValues(alpha: 0.35),
        width: 1,
      );
    }

    return Container(
      constraints: BoxConstraints(
        minWidth: isHero ? 88 : 58,
        maxWidth: isHero ? 132 : 92,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isHero ? 16 : 10,
        vertical: isHero ? 12 : 7,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(isHero ? 14 : 10),
        border: border,
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          match.scoreOrVs,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            color: textColor,
            fontSize: isHero
                ? (hasStarted ? 26 : 22)
                : (hasStarted ? 15.5 : 13.5),
            fontWeight: isLive ? FontWeight.w900 : FontWeight.w800,
            letterSpacing: hasStarted ? 0.5 : 1.1,
            height: 1.1,
            fontFeatures: MatchBroadcastStyle.tabularFigures,
          ),
        ),
      ),
    );
  }
}
