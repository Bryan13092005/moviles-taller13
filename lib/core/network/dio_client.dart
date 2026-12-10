import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:football_matches_app/core/config/env_config.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';

/// Cliente HTTP centralizado basado en [Dio] para consumir la API de Footballdata.io.
///
/// Configura:
/// - `baseUrl`: `https://footballdata.io/api/v1`
/// - Timeouts de 15 segundos (`connectTimeout`, `receiveTimeout`, `sendTimeout`)
/// - Interceptor para inyectar `Authorization: Bearer <FOOTBALL_API_KEY>`,
///   registrar detalles técnicos en consola ante errores y mapear errores HTTP
///   y respuestas JSON `{"success": false, "error": {"code": "...", "message": "..."}}`
///   a excepciones tipadas ([AppException]).
class DioClient {
  DioClient({
    Dio? dio,
    String Function()? apiKeyProvider,
  }) : _dio = dio ?? _buildBaseDio() {
    _dio.interceptors.add(
      _FootballApiInterceptor(
        apiKeyProvider ?? () => EnvConfig.footballApiKey,
      ),
    );
  }

  static const String baseUrl = 'https://footballdata.io/api/v1';
  static const Duration timeoutDuration = Duration(seconds: 15);

  final Dio _dio;

  /// Instancia configurada de [Dio] lista para ser inyectada en datasources.
  Dio get dio => _dio;

  static Dio _buildBaseDio() {
    return Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: timeoutDuration,
        receiveTimeout: timeoutDuration,
        sendTimeout: timeoutDuration,
        headers: const <String, dynamic>{
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        responseType: ResponseType.json,
      ),
    );
  }

  /// Ejecuta una petición HTTP `GET` y propaga directamente una [AppException]
  /// tipada en caso de fallo.
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (error) {
      throw extractAppException(error);
    }
  }

  /// Extrae la [AppException] mapeada desde un [DioException] o crea una
  /// [NetworkException] de respaldo si no fue transformada previamente.
  static AppException extractAppException(DioException error) {
    final innerError = error.error;
    if (innerError is AppException) {
      return innerError;
    }

    return _FootballApiInterceptor.mapDioException(error);
  }
}

class _FootballApiInterceptor extends Interceptor {
  _FootballApiInterceptor(this._apiKeyProvider);

  final String Function() _apiKeyProvider;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    try {
      final apiKey = _apiKeyProvider();
      options.headers['Authorization'] = 'Bearer $apiKey';
      handler.next(options);
    } catch (error) {
      final authException = AuthException(
        statusCode: 401,
        userMessage:
            'No se pudo autenticar la solicitud. Verifica la configuración de la API Key.',
        technicalDetail: 'Error al obtener FOOTBALL_API_KEY: $error',
        errorCode: 'MISSING_API_KEY',
      );
      _logError(
        method: options.method,
        path: options.path,
        statusCode: authException.statusCode,
        dioType: DioExceptionType.unknown,
        exception: authException,
      );
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          error: authException,
          message: authException.userMessage,
        ),
      );
    }
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final data = response.data;
    if (data is Map<String, dynamic> && data['success'] == false) {
      final parsedError = _parseApiErrorPayload(data);
      final statusCode = response.statusCode ?? 400;
      final mappedException = _mapStatusCodeToException(
        statusCode: statusCode,
        dioType: DioExceptionType.badResponse,
        apiErrorCode: parsedError.code,
        apiErrorMessage: parsedError.message,
      );
      _logError(
        method: response.requestOptions.method,
        path: response.requestOptions.path,
        statusCode: statusCode,
        dioType: DioExceptionType.badResponse,
        exception: mappedException,
      );
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: mappedException,
          message: mappedException.userMessage,
        ),
      );
      return;
    }

    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final mappedException = err.error is AppException
        ? err.error! as AppException
        : mapDioException(err);

    _logError(
      method: err.requestOptions.method,
      path: err.requestOptions.path,
      statusCode: err.response?.statusCode ?? mappedException.statusCode,
      dioType: err.type,
      exception: mappedException,
    );

    handler.reject(
      err.copyWith(
        error: mappedException,
        message: mappedException.userMessage,
      ),
    );
  }

  static AppException mapDioException(DioException err) {
    final statusCode = err.response?.statusCode;
    final parsedError = _parseApiErrorPayload(err.response?.data);

    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return NetworkException(
          statusCode: statusCode,
          userMessage:
              'La solicitud tardó demasiado en responder. Verifica tu conexión e intenta nuevamente.',
          technicalDetail:
              'DioExceptionType.${err.type.name} | statusCode=${statusCode ?? "N/A"} | message=${err.message ?? "timeout"}',
          errorCode: parsedError.code,
        );

      case DioExceptionType.connectionError:
        return NetworkException(
          statusCode: statusCode,
          userMessage:
              'No se pudo conectar con el servidor. Verifica tu conexión a internet.',
          technicalDetail:
              'DioExceptionType.${err.type.name} | statusCode=${statusCode ?? "N/A"} | message=${err.message ?? err.error}',
          errorCode: parsedError.code,
        );

      case DioExceptionType.badCertificate:
        return NetworkException(
          statusCode: statusCode,
          userMessage:
              'No se pudo establecer una conexión segura con el servidor.',
          technicalDetail:
              'DioExceptionType.${err.type.name} | statusCode=${statusCode ?? "N/A"} | message=${err.message ?? err.error}',
          errorCode: parsedError.code,
        );

      case DioExceptionType.cancel:
        return NetworkException(
          statusCode: statusCode,
          userMessage: 'La solicitud fue cancelada antes de completarse.',
          technicalDetail:
              'DioExceptionType.${err.type.name} | statusCode=${statusCode ?? "N/A"} | message=${err.message ?? "cancelled"}',
          errorCode: parsedError.code,
        );

      case DioExceptionType.badResponse:
        return _mapStatusCodeToException(
          statusCode: statusCode,
          dioType: err.type,
          apiErrorCode: parsedError.code,
          apiErrorMessage: parsedError.message ?? err.message,
        );

      case DioExceptionType.unknown:
        if (statusCode != null) {
          return _mapStatusCodeToException(
            statusCode: statusCode,
            dioType: err.type,
            apiErrorCode: parsedError.code,
            apiErrorMessage: parsedError.message ?? err.message,
          );
        }
        return NetworkException(
          userMessage:
              'Ocurrió un problema de conexión inesperado. Intenta nuevamente.',
          technicalDetail:
              'DioExceptionType.${err.type.name} | statusCode=N/A | error=${err.error ?? err.message}',
          errorCode: parsedError.code,
        );
    }
  }

  static AppException _mapStatusCodeToException({
    required int? statusCode,
    required DioExceptionType dioType,
    String? apiErrorCode,
    String? apiErrorMessage,
  }) {
    final detail =
        'DioExceptionType.${dioType.name} | '
        'statusCode=${statusCode ?? "N/A"} | '
        'code=${apiErrorCode ?? "N/A"} | '
        'message=${apiErrorMessage ?? "Sin detalle del servidor"}';

    switch (statusCode) {
      case 400:
        return ServerException(
          statusCode: 400,
          userMessage:
              'La solicitud no es válida. Verifica los datos e intenta nuevamente.',
          technicalDetail: detail,
          errorCode: apiErrorCode,
        );

      case 401:
        return AuthException(
          statusCode: 401,
          userMessage:
              'No autorizado. Verifica que tu API Key de Footballdata.io sea válida.',
          technicalDetail: detail,
          errorCode: apiErrorCode,
        );

      case 403:
        return AuthException(
          statusCode: 403,
          userMessage:
              'Acceso denegado. Tu cuenta o plan actual no tiene permisos para este recurso.',
          technicalDetail: detail,
          errorCode: apiErrorCode,
        );

      case 404:
        return ServerException(
          statusCode: 404,
          userMessage: 'No se encontró la información solicitada.',
          technicalDetail: detail,
          errorCode: apiErrorCode,
        );

      case 429:
        return RateLimitException(
          statusCode: 429,
          userMessage:
              'Se ha excedido el límite de peticiones permitidas. Intenta nuevamente más tarde.',
          technicalDetail: detail,
          errorCode: apiErrorCode,
        );

      default:
        return ServerException(
          statusCode: statusCode,
          userMessage:
              'El servicio no está disponible en este momento. Intenta nuevamente más tarde.',
          technicalDetail: detail,
          errorCode: apiErrorCode,
        );
    }
  }

  /// Extrae `{code, message}` desde el formato JSON:
  /// `{"success": false, "error": {"code": "...", "message": "..."}}`.
  static ({String? code, String? message}) _parseApiErrorPayload(
    dynamic payload,
  ) {
    if (payload is! Map) {
      return (code: null, message: null);
    }

    final errorNode = payload['error'];
    if (errorNode is Map) {
      final code = errorNode['code']?.toString().trim();
      final message = errorNode['message']?.toString().trim();
      return (
        code: (code != null && code.isNotEmpty) ? code : null,
        message: (message != null && message.isNotEmpty) ? message : null,
      );
    }

    final fallbackMessage = payload['message']?.toString().trim();
    return (
      code: null,
      message: (fallbackMessage != null && fallbackMessage.isNotEmpty)
          ? fallbackMessage
          : null,
    );
  }

  static void _logError({
    required String method,
    required String path,
    required int? statusCode,
    required DioExceptionType dioType,
    required AppException exception,
  }) {
    debugPrint(
      '[DioClient] Error HTTP | $method $path | '
      'statusCode: ${statusCode ?? "N/A"} | '
      'DioExceptionType: ${dioType.name} | '
      '${exception.consoleMessage}',
    );
  }
}
