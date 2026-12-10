import 'package:material_ui/material_ui.dart';

/// Widget reutilizable para mostrar el escudo de un equipo o competición desde
/// red, con respaldo visual limpio (escudo/iniciales) cuando la URL no existe,
/// está cargando o falla la descarga.
class TeamLogo extends StatelessWidget {
  const TeamLogo({
    super.key,
    required this.logoUrl,
    required this.teamName,
    this.size = 28,
    this.fallbackIcon = Icons.shield_outlined,
  });

  /// URL HTTP/HTTPS del escudo reportado por la API.
  final String? logoUrl;

  /// Nombre del equipo (usado para semántica y respaldo visual).
  final String teamName;

  /// Tamaño cuadrado del contenedor del escudo en píxeles lógicos.
  final double size;

  /// Icono de respaldo si no hay imagen disponible.
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final trimmedUrl = logoUrl?.trim();
    final hasValidUrl = trimmedUrl != null &&
        (trimmedUrl.startsWith('https://') || trimmedUrl.startsWith('http://'));

    final padding = (size * 0.12).clamp(2.0, 6.0);

    return Semantics(
      label: 'Escudo de $teamName',
      image: true,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
          shape: BoxShape.circle,
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
            width: 0.8,
          ),
        ),
        alignment: Alignment.center,
        child: hasValidUrl
            ? Image.network(
                trimmedUrl,
                width: size - (padding * 2),
                height: size - (padding * 2),
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                loadingBuilder: (
                  BuildContext context,
                  Widget child,
                  ImageChunkEvent? loadingProgress,
                ) {
                  if (loadingProgress == null) {
                    return child;
                  }
                  return _FallbackBadge(
                    size: size,
                    icon: fallbackIcon,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                  );
                },
                errorBuilder: (
                  BuildContext context,
                  Object error,
                  StackTrace? stackTrace,
                ) {
                  return _FallbackBadge(
                    size: size,
                    icon: fallbackIcon,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                  );
                },
              )
            : _FallbackBadge(
                size: size,
                icon: fallbackIcon,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
      ),
    );
  }
}

class _FallbackBadge extends StatelessWidget {
  const _FallbackBadge({
    required this.size,
    required this.icon,
    required this.color,
  });

  final double size;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      size: (size * 0.56).clamp(12.0, 32.0),
      color: color,
    );
  }
}
