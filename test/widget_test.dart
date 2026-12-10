import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_matches_app/core/config/env_config.dart';
import 'package:football_matches_app/core/errors/exceptions.dart';
import 'package:football_matches_app/core/network/dio_client.dart';
import 'package:football_matches_app/features/matches/domain/entities/match_entity.dart';
import 'package:football_matches_app/features/matches/domain/repositories/matches_repository.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_matches_by_date.dart';
import 'package:football_matches_app/main.dart';

class _EmptyMatchesRepository implements MatchesRepository {
  @override
  Future<List<MatchEntity>> getMatchesByDate(DateTime date) async =>
      const <MatchEntity>[];

  @override
  Future<MatchEntity> getMatchDetail(String matchId) {
    throw UnimplementedError('getMatchDetail no requerido en este smoke test');
  }
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  RequestOptions? lastRequestOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    lastRequestOptions = options;
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('EnvConfig', () {
    test('lee FOOTBALL_API_KEY cuando está definida', () {
      dotenv.loadFromString(envString: 'FOOTBALL_API_KEY=test_api_key_123');

      expect(EnvConfig.isLoaded, isTrue);
      expect(EnvConfig.hasFootballApiKey, isTrue);
      expect(EnvConfig.footballApiKey, 'test_api_key_123');
    });

    test('lanza StateError cuando FOOTBALL_API_KEY está vacía', () {
      dotenv.loadFromString(envString: 'FOOTBALL_API_KEY=   ');

      expect(EnvConfig.hasFootballApiKey, isFalse);
      expect(() => EnvConfig.footballApiKey, throwsStateError);
    });
  });

  group('DioClient', () {
    test('configura baseUrl y timeouts de 15 segundos', () {
      final client = DioClient(apiKeyProvider: () => 'dummy_key');

      expect(client.dio.options.baseUrl, 'https://footballdata.io/api/v1');
      expect(client.dio.options.connectTimeout, const Duration(seconds: 15));
      expect(client.dio.options.receiveTimeout, const Duration(seconds: 15));
      expect(client.dio.options.sendTimeout, const Duration(seconds: 15));
    });

    test('inyecta automáticamente el header Authorization Bearer', () async {
      final client = DioClient(apiKeyProvider: () => 'secret_token_xyz');
      final adapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '{"success": true, "data": []}',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
      client.dio.httpClientAdapter = adapter;

      final response = await client.get<Map<String, dynamic>>(
        '/matches/date/2026-12-10',
      );

      expect(response.statusCode, 200);
      expect(
        adapter.lastRequestOptions?.headers['Authorization'],
        'Bearer secret_token_xyz',
      );
    });

    test('mapea HTTP 401 con JSON de error a AuthException', () async {
      final client = DioClient(apiKeyProvider: () => 'invalid_key');
      client.dio.httpClientAdapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '{"success": false, "error": {"code": "INVALID_API_KEY", "message": "Invalid token"}}',
          401,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      await expectLater(
        () => client.get<dynamic>('/matches/date/2026-12-10'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.errorCode, 'errorCode', 'INVALID_API_KEY')
              .having((e) => e.technicalDetail, 'technicalDetail', contains('Invalid token')),
        ),
      );
    });

    test('mapea HTTP 403 a AuthException', () async {
      final client = DioClient(apiKeyProvider: () => 'free_key');
      client.dio.httpClientAdapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '{"success": false, "error": {"code": "FORBIDDEN", "message": "Plan restricted"}}',
          403,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      await expectLater(
        () => client.get<dynamic>('/matches/123'),
        throwsA(
          isA<AuthException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.errorCode, 'errorCode', 'FORBIDDEN'),
        ),
      );
    });

    test('mapea HTTP 429 a RateLimitException', () async {
      final client = DioClient(apiKeyProvider: () => 'key');
      client.dio.httpClientAdapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '{"success": false, "error": {"code": "RATE_LIMIT_EXCEEDED", "message": "Too many requests"}}',
          429,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      await expectLater(
        () => client.get<dynamic>('/matches/date/2026-12-10'),
        throwsA(
          isA<RateLimitException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having((e) => e.errorCode, 'errorCode', 'RATE_LIMIT_EXCEEDED'),
        ),
      );
    });

    test('mapea HTTP 400 y 404 a ServerException', () async {
      final client = DioClient(apiKeyProvider: () => 'key');

      client.dio.httpClientAdapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '{"success": false, "error": {"code": "BAD_REQUEST", "message": "Invalid date format"}}',
          400,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      await expectLater(
        () => client.get<dynamic>('/matches/date/invalid'),
        throwsA(
          isA<ServerException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.errorCode, 'errorCode', 'BAD_REQUEST'),
        ),
      );

      client.dio.httpClientAdapter = _StubAdapter(
        (_) async => ResponseBody.fromString(
          '{"success": false, "error": {"code": "NOT_FOUND", "message": "Match not found"}}',
          404,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

      await expectLater(
        () => client.get<dynamic>('/matches/999999'),
        throwsA(
          isA<ServerException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.errorCode, 'errorCode', 'NOT_FOUND'),
        ),
      );
    });

    test('mapea errores de timeout a NetworkException', () async {
      final client = DioClient(apiKeyProvider: () => 'key');
      client.dio.httpClientAdapter = _StubAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
          message: 'Receive timeout',
        );
      });

      await expectLater(
        () => client.get<dynamic>('/matches/date/2026-12-10'),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.technicalDetail,
            'technicalDetail',
            contains('receiveTimeout'),
          ),
        ),
      );
    });
  });

  testWidgets('FootballMatchesApp renderiza la pantalla inicial MatchesPage', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      FootballMatchesApp(
        getMatchesByDate: GetMatchesByDate(_EmptyMatchesRepository()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Football Matches'), findsOneWidget);
    expect(
      find.text('No hay partidos programados para esta fecha'),
      findsOneWidget,
    );
  });
}
