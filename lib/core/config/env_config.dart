import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Clase de configuración para acceder de forma segura a las variables
/// de entorno declaradas en `.env` mediante `flutter_dotenv`.
class EnvConfig {
  const EnvConfig._();

  static const String _footballApiKeyName = 'FOOTBALL_API_KEY';

  /// Indica si el archivo `.env` ya fue cargado en memoria.
  static bool get isLoaded => dotenv.isInitialized;

  /// Retorna la API Key de Footballdata.io (`FOOTBALL_API_KEY`).
  ///
  /// Lanza [StateError] si `.env` no fue inicializado o si la clave no está
  /// configurada o está vacía.
  static String get footballApiKey {
    if (!dotenv.isInitialized) {
      throw StateError(
        'Variables de entorno no inicializadas. '
        'Ejecuta dotenv.load(fileName: ".env") antes de usar EnvConfig.',
      );
    }

    final apiKey = dotenv.maybeGet(_footballApiKeyName)?.trim();
    if (apiKey == null || apiKey.isEmpty) {
      throw StateError(
        'La variable de entorno $_footballApiKeyName no está configurada o está vacía en .env.',
      );
    }

    return apiKey;
  }

  /// Verifica de forma segura si `FOOTBALL_API_KEY` existe y no está vacía.
  static bool get hasFootballApiKey {
    if (!dotenv.isInitialized) {
      return false;
    }

    final apiKey = dotenv.maybeGet(_footballApiKeyName)?.trim();
    return apiKey != null && apiKey.isNotEmpty;
  }
}
