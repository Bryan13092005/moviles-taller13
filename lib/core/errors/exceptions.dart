/// Excepción base de la aplicación para errores de red, servidor, autenticación
/// y límites de consumo de la API.
///
/// Separa explícitamente:
/// - [userMessage]: texto claro y comprensible para mostrar en la interfaz.
/// - [technicalDetail]: información técnica para registro en consola/depuración.
/// - [statusCode]: código HTTP asociado (`400`, `401`, `403`, `404`, `429`, `5xx`),
///   o `null` cuando el fallo ocurrió antes de recibir una respuesta HTTP.
/// - [errorCode]: código de error reportado por el cuerpo JSON del backend.
abstract class AppException implements Exception {
  const AppException({
    required this.userMessage,
    required this.technicalDetail,
    this.statusCode,
    this.errorCode,
  });

  /// Código de estado HTTP (por ejemplo: 400, 401, 403, 404, 429, 500).
  final int? statusCode;

  /// Mensaje amigable listo para mostrarse al usuario final en la UI.
  final String userMessage;

  /// Detalle técnico para depuración en consola (nunca mostrar directamente en UI).
  final String technicalDetail;

  /// Código de error devuelto por la API en `error.code`, si está disponible.
  final String? errorCode;

  /// Representación estructurada pensada para logs en consola.
  String get consoleMessage =>
      '[$runtimeType] statusCode=${statusCode ?? "N/A"} '
      'errorCode=${errorCode ?? "N/A"} '
      'detail=$technicalDetail';

  @override
  String toString() => consoleMessage;
}

/// Error devuelto por el servidor o por una solicitud inválida (`400`, `404`, `5xx`
/// o respuestas con `"success": false`).
class ServerException extends AppException {
  const ServerException({
    required super.userMessage,
    required super.technicalDetail,
    super.statusCode,
    super.errorCode,
  });
}

/// Error de transporte, falta de conexión o agotamiento de tiempo de espera
/// (`connectTimeout`, `sendTimeout`, `receiveTimeout`, `connectionError`).
class NetworkException extends AppException {
  const NetworkException({
    required super.userMessage,
    required super.technicalDetail,
    super.statusCode,
    super.errorCode,
  });
}

/// Error de cuota o límite de peticiones excedido (`429 Too Many Requests`).
class RateLimitException extends AppException {
  const RateLimitException({
    super.statusCode = 429,
    super.userMessage =
        'Se ha excedido el límite de peticiones a la API. Intenta nuevamente más tarde.',
    required super.technicalDetail,
    super.errorCode,
  });
}

/// Error de autenticación o autorización (`401 Unauthorized`, `403 Forbidden`,
/// o ausencia/configuración inválida de la API Key).
class AuthException extends AppException {
  const AuthException({
    required super.userMessage,
    required super.technicalDetail,
    super.statusCode,
    super.errorCode,
  });
}
