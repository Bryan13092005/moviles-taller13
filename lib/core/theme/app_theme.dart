import 'dart:ui' show FontFeature;

import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:material_ui/material_ui.dart';

/// Paleta oficial "Matchday Broadcast / Estadio Nocturno Tecnológico".
///
/// Derivada exclusivamente de **Abyss** (`#00264A`), **Cyber** (`#76F6FD`),
/// **Volt** (`#00FA00`), blanco puro (`#FFFFFF`) y sus variantes tonales.
abstract final class AppColors {
  /// Lienzo principal nocturno de estadio y texto oscuro sobre acentos luminosos.
  static const Color abyss = Color(0xFF00264A);

  /// Tono más profundo derivado de Abyss para pozos de marcador y badges técnicos.
  static const Color abyssDeep = Color(0xFF001B36);

  /// Superficie elevada para tarjetas de partido y bloques de detalle.
  static const Color abyssSurface = Color(0xFF04335E);

  /// Contenedores secundarios, pozos de escudo y superficies auxiliares.
  static const Color abyssSurfaceSecondary = Color(0xFF083F70);

  /// Estado tonal de realce táctil derivado de Abyss.
  static const Color abyssSurfaceHighlight = Color(0xFF0C4A82);

  /// Identidad técnica, navegación, DatePicker, badges y divisores luminosos.
  static const Color cyber = Color(0xFF76F6FD);

  /// Blanco azulado claro derivado de Cyber para lectura cómoda sobre Abyss.
  static const Color cyberIce = Color(0xFFE6FEFF);

  /// Metadatos secundarios teñidos desde Cyber sobre Abyss (alto contraste).
  static const Color cyberMuted = Color(0xFF9AD9E6);

  /// Acento de máxima energía para indicadores EN VIVO y selección activa.
  ///
  /// Siempre debe combinarse con texto oscuro [abyss] encima (contraste WCAG AAA).
  static const Color volt = Color(0xFF00FA00);

  /// Blanco puro para nombres de equipos, marcadores y encabezados principales.
  static const Color pureWhite = Color(0xFFFFFFFF);
}

/// Utilidades de presentación para clasificar estados visuales del partido y
/// proveer características tipográficas de marcador televisivo.
abstract final class MatchBroadcastStyle {
  /// Característica tipográfica obligatoria para cifras perfectamente alineadas.
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static const Set<String> _finishedStatuses = <String>{
    'FT',
    'FINISHED',
    'COMPLETE',
    'COMPLETED',
    'AET',
    'PEN',
    'AWD',
    'WO',
    'FINAL',
  };

  /// Determina si un partido ya iniciado (según [MatchEntity.hasStarted]) está
  /// actualmente en curso / en vivo para destacar su estado con [AppColors.volt].
  static bool isLive(MatchEntity match) {
    if (!match.hasStarted) {
      return false;
    }
    final normalized = match.status.trim().toUpperCase();
    if (normalized.isEmpty) {
      return false;
    }
    return !_finishedStatuses.contains(normalized);
  }

  /// Determina si un partido ya iniciado finalizó.
  static bool isFinished(MatchEntity match) =>
      match.hasStarted && !isLive(match);

  /// Indica si el equipo local va ganando o ganó el encuentro.
  static bool isHomeLeading(MatchEntity match) =>
      match.hasStarted &&
      match.homeScore != null &&
      match.awayScore != null &&
      match.homeScore! > match.awayScore!;

  /// Indica si el equipo visitante va ganando o ganó el encuentro.
  static bool isAwayLeading(MatchEntity match) =>
      match.hasStarted &&
      match.homeScore != null &&
      match.awayScore != null &&
      match.awayScore! > match.homeScore!;
}

/// Tema central de la aplicación con estética Matchday Broadcast.
abstract final class AppTheme {
  static const Duration fastMotion = Duration(milliseconds: 200);
  static const Duration standardMotion = Duration(milliseconds: 300);

  /// ColorScheme oscuro basado exclusivamente en Abyss, Cyber y Volt.
  static const ColorScheme _colorScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.cyber,
    onPrimary: AppColors.abyss,
    primaryContainer: AppColors.abyssSurfaceSecondary,
    onPrimaryContainer: AppColors.cyberIce,
    secondary: AppColors.volt,
    onSecondary: AppColors.abyss,
    secondaryContainer: AppColors.abyssSurfaceSecondary,
    onSecondaryContainer: AppColors.cyberIce,
    tertiary: AppColors.cyberIce,
    onTertiary: AppColors.abyss,
    tertiaryContainer: AppColors.abyssDeep,
    onTertiaryContainer: AppColors.cyber,
    error: AppColors.cyber,
    onError: AppColors.abyss,
    errorContainer: AppColors.abyssSurfaceSecondary,
    onErrorContainer: AppColors.cyberIce,
    surface: AppColors.abyss,
    onSurface: AppColors.pureWhite,
    surfaceContainerLowest: AppColors.abyssDeep,
    surfaceContainerLow: AppColors.abyss,
    surfaceContainer: AppColors.abyssSurface,
    surfaceContainerHigh: AppColors.abyssSurfaceSecondary,
    surfaceContainerHighest: AppColors.abyssSurfaceHighlight,
    onSurfaceVariant: AppColors.cyberMuted,
    outline: AppColors.cyber,
    outlineVariant: AppColors.abyssSurfaceHighlight,
    shadow: AppColors.abyssDeep,
    scrim: AppColors.abyssDeep,
    inverseSurface: AppColors.cyberIce,
    onInverseSurface: AppColors.abyss,
    inversePrimary: AppColors.abyss,
  );

  /// Configuración del DatePicker nativo alineada a la paleta Abyss/Cyber/Volt.
  static DatePickerThemeData get datePickerTheme => DatePickerThemeData(
    backgroundColor: AppColors.abyss,
    surfaceTintColor: Colors.transparent,
    elevation: 8,
    shadowColor: AppColors.abyssDeep,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(
        color: AppColors.cyber.withValues(alpha: 0.35),
        width: 1.2,
      ),
    ),
    headerBackgroundColor: AppColors.abyssSurface,
    headerForegroundColor: AppColors.pureWhite,
    headerHelpStyle: const TextStyle(
      color: AppColors.cyber,
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
    ),
    headerHeadlineStyle: const TextStyle(
      color: AppColors.pureWhite,
      fontSize: 28,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      fontFeatures: MatchBroadcastStyle.tabularFigures,
    ),
    weekdayStyle: const TextStyle(
      color: AppColors.cyber,
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    ),
    dayStyle: const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      fontFeatures: MatchBroadcastStyle.tabularFigures,
    ),
    dayForegroundColor: WidgetStateProperty.resolveWith<Color?>((
      Set<WidgetState> states,
    ) {
      if (states.contains(WidgetState.selected)) {
        return AppColors.abyss;
      }
      if (states.contains(WidgetState.disabled)) {
        return AppColors.cyberMuted.withValues(alpha: 0.28);
      }
      return AppColors.cyberIce;
    }),
    dayBackgroundColor: WidgetStateProperty.resolveWith<Color?>((
      Set<WidgetState> states,
    ) {
      if (states.contains(WidgetState.selected)) {
        return AppColors.volt;
      }
      return Colors.transparent;
    }),
    dayOverlayColor: WidgetStateProperty.resolveWith<Color?>((
      Set<WidgetState> states,
    ) {
      if (states.contains(WidgetState.selected)) {
        return AppColors.abyss.withValues(alpha: 0.14);
      }
      return AppColors.cyber.withValues(alpha: 0.14);
    }),
    todayForegroundColor: WidgetStateProperty.resolveWith<Color?>((
      Set<WidgetState> states,
    ) {
      if (states.contains(WidgetState.selected)) {
        return AppColors.abyss;
      }
      return AppColors.cyber;
    }),
    todayBackgroundColor: WidgetStateProperty.resolveWith<Color?>((
      Set<WidgetState> states,
    ) {
      if (states.contains(WidgetState.selected)) {
        return AppColors.volt;
      }
      return AppColors.abyssSurfaceSecondary;
    }),
    todayBorder: const BorderSide(color: AppColors.cyber, width: 1.5),
    yearStyle: const TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      fontFeatures: MatchBroadcastStyle.tabularFigures,
    ),
    yearForegroundColor: WidgetStateProperty.resolveWith<Color?>((
      Set<WidgetState> states,
    ) {
      if (states.contains(WidgetState.selected)) {
        return AppColors.abyss;
      }
      if (states.contains(WidgetState.disabled)) {
        return AppColors.cyberMuted.withValues(alpha: 0.28);
      }
      return AppColors.cyberIce;
    }),
    yearBackgroundColor: WidgetStateProperty.resolveWith<Color?>((
      Set<WidgetState> states,
    ) {
      if (states.contains(WidgetState.selected)) {
        return AppColors.volt;
      }
      return Colors.transparent;
    }),
    dividerColor: AppColors.cyber.withValues(alpha: 0.20),
    cancelButtonStyle: TextButton.styleFrom(
      foregroundColor: AppColors.cyber,
      textStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    ),
    confirmButtonStyle: TextButton.styleFrom(
      foregroundColor: AppColors.abyss,
      backgroundColor: AppColors.volt,
      textStyle: const TextStyle(
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );

  /// Tema oscuro principal utilizado por [FootballMatchesApp].
  static ThemeData get darkTheme {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: _colorScheme,
      scaffoldBackgroundColor: AppColors.abyss,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.abyss,
      canvasColor: AppColors.abyss,
      splashColor: AppColors.cyber.withValues(alpha: 0.14),
      highlightColor: AppColors.abyssSurfaceHighlight.withValues(alpha: 0.28),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.volt,
        selectionColor: AppColors.cyber.withValues(alpha: 0.26),
        selectionHandleColor: AppColors.cyber,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.abyss,
        foregroundColor: AppColors.pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AppColors.pureWhite,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        iconTheme: IconThemeData(color: AppColors.cyberIce),
      ),
      cardTheme: CardThemeData(
        color: AppColors.abyssSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: AppColors.cyber.withValues(alpha: 0.20),
            width: 1,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.cyber.withValues(alpha: 0.20),
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.volt,
        circularTrackColor: AppColors.abyssSurfaceSecondary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.volt,
          foregroundColor: AppColors.abyss,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.cyber,
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.abyssDeep,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.cyber.withValues(alpha: 0.35)),
        ),
        textStyle: const TextStyle(
          color: AppColors.cyberIce,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      datePickerTheme: datePickerTheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: _BroadcastPageTransitionsBuilder(),
          TargetPlatform.iOS: _BroadcastPageTransitionsBuilder(),
          TargetPlatform.macOS: _BroadcastPageTransitionsBuilder(),
          TargetPlatform.windows: _BroadcastPageTransitionsBuilder(),
          TargetPlatform.linux: _BroadcastPageTransitionsBuilder(),
        },
      ),
      textTheme: base.textTheme.copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          color: AppColors.pureWhite,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          color: AppColors.pureWhite,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          color: AppColors.pureWhite,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleSmall: base.textTheme.titleSmall?.copyWith(
          color: AppColors.cyberIce,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(
          color: AppColors.cyberIce,
          height: 1.35,
        ),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(
          color: AppColors.pureWhite,
          height: 1.3,
        ),
        bodySmall: base.textTheme.bodySmall?.copyWith(
          color: AppColors.cyberMuted,
          height: 1.3,
        ),
        labelLarge: base.textTheme.labelLarge?.copyWith(
          color: AppColors.cyberIce,
          fontWeight: FontWeight.w700,
        ),
        labelMedium: base.textTheme.labelMedium?.copyWith(
          color: AppColors.cyberMuted,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: base.textTheme.labelSmall?.copyWith(
          color: AppColors.cyberMuted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Tema dedicado para envolver `showDatePicker` de forma consistente incluso
  /// cuando la pantalla se monta de forma aislada.
  static ThemeData datePickerOverlayTheme(BuildContext context) {
    return darkTheme;
  }
}

/// Transición de navegación fluida basada en `Curves.easeOutCubic` compatible
/// con `MaterialPageRoute` y vuelos `Hero`.
class _BroadcastPageTransitionsBuilder extends PageTransitionsBuilder {
  const _BroadcastPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.03, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
