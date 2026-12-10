import 'package:material_ui/material_ui.dart';

/// Widget reutilizable para mostrar el escudo de un equipo o competición desde
/// red, con soporte de URL alternativa (`fallbackLogoUrl`) y respaldo visual
/// limpio cuando la imagen no existe, está cargando o falla la descarga.
class TeamLogo extends StatelessWidget {
  const TeamLogo({
    super.key,
    required this.logoUrl,
    required this.teamName,
    this.fallbackLogoUrl,
    this.size = 28,
    this.fallbackIcon = Icons.shield_outlined,
  });

  /// URL principal HTTP/HTTPS del escudo reportado por la API.
  final String? logoUrl;

  /// URL alternativa del escudo (por ejemplo la del listado si el detalle falla).
  final String? fallbackLogoUrl;

  /// Nombre del equipo (usado para semántica y respaldo visual).
  final String teamName;

  /// Tamaño cuadrado del contenedor del escudo en píxeles lógicos.
  final double size;

  /// Icono de respaldo si no hay imagen disponible.
  final IconData fallbackIcon;

  static bool _isValidHttpUrl(String? url) {
    final trimmed = url?.trim();
    return trimmed != null &&
        (trimmed.startsWith('https://') || trimmed.startsWith('http://'));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryUrl = _isValidHttpUrl(logoUrl) ? logoUrl!.trim() : null;
    final secondaryUrl =
        _isValidHttpUrl(fallbackLogoUrl) &&
            fallbackLogoUrl!.trim() != primaryUrl
        ? fallbackLogoUrl!.trim()
        : null;

    final effectiveUrl = primaryUrl ?? secondaryUrl;
    final retryUrl = primaryUrl != null ? secondaryUrl : null;
    final padding = (size * 0.12).clamp(2.0, 6.0);
    final imageDimension = size - (padding * 2);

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
        child: effectiveUrl != null
            ? _NetworkCrestImage(
                url: effectiveUrl,
                fallbackUrl: retryUrl,
                dimension: imageDimension,
                fallbackSize: size,
                fallbackIcon: fallbackIcon,
                loadingColor: colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.5,
                ),
                errorColor: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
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

class _NetworkCrestImage extends StatelessWidget {
  const _NetworkCrestImage({
    required this.url,
    this.fallbackUrl,
    required this.dimension,
    required this.fallbackSize,
    required this.fallbackIcon,
    required this.loadingColor,
    required this.errorColor,
  });

  final String url;
  final String? fallbackUrl;
  final double dimension;
  final double fallbackSize;
  final IconData fallbackIcon;
  final Color loadingColor;
  final Color errorColor;

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      width: dimension,
      height: dimension,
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
          size: fallbackSize,
          icon: fallbackIcon,
          color: loadingColor,
        );
      },
      errorBuilder: (
        BuildContext context,
        Object error,
        StackTrace? stackTrace,
      ) {
        if (fallbackUrl != null) {
          return _NetworkCrestImage(
            url: fallbackUrl!,
            dimension: dimension,
            fallbackSize: fallbackSize,
            fallbackIcon: fallbackIcon,
            loadingColor: loadingColor,
            errorColor: errorColor,
          );
        }
        return _FallbackBadge(
          size: fallbackSize,
          icon: fallbackIcon,
          color: errorColor,
        );
      },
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
