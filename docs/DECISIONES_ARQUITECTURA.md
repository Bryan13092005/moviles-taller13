# Decisiones de Arquitectura — `football_matches_app`

> Documento vivo de decisiones técnicas, contratos de red, modelos creados y estado de avance por historia de usuario.

---

## 1. Arquitectura General y Stack Técnico

El proyecto implementa **Clean Architecture** con **Vertical Slicing por feature**, separando la infraestructura transversal en `lib/core/` y cada funcionalidad de negocio en `lib/features/<feature>/` dividida en las capas `data`, `domain` y `presentation`.

### Stack verificado (`SETUP.md` y `pubspec.yaml`)
- **Framework:** Flutter (Dart SDK `^3.14.0`, UI con `material_ui: ^1.1.0`).
- **Cliente HTTP:** `dio: ^5.11.1` (satisface el requisito `^5.7.0` de `SETUP.md`).
- **Variables de entorno:** `flutter_dotenv: ^6.0.2` (satisface el requisito `^5.2.1` de `SETUP.md`), con asset `.env` declarado en `pubspec.yaml` y excluido del control de versiones en `.gitignore`.
- **Navegación:** Nativa imperativa mediante `Navigator.push` / `Navigator.pop`.
- **Gestión de estado asíncrono:** Nativa mediante `FutureBuilder` (`ConnectionState.waiting`, `snapshot.hasError`, `snapshot.hasData`).

---

## 2. Decisiones Técnicas (ADRs)

### ADR-01: Gestión segura de variables de entorno (`EnvConfig`)
- **Archivo:** `lib/core/config/env_config.dart`
- **Implementación:**
  - `EnvConfig.isLoaded`: verifica si `dotenv.isInitialized` es verdadero.
  - `EnvConfig.footballApiKey`: lee `FOOTBALL_API_KEY` usando `dotenv.maybeGet`, aplica `.trim()` y lanza `StateError` descriptivo si `.env` no fue inicializado o si la clave falta/está vacía.
  - `EnvConfig.hasFootballApiKey`: comprobación booleana segura sin lanzar excepciones.
- **Justificación:** Centraliza el acceso a secretos, previene errores silenciosos por configuración faltante y evita exponer el valor de la API Key en logs o mensajes al usuario.

### ADR-02: Excepciones tipadas con separación UI / Consola (`AppException`)
- **Archivo:** `lib/core/errors/exceptions.dart`
- **Implementación:**
  - Clase base `AppException implements Exception` con:
    - `statusCode` (`int?`): código HTTP (`400`, `401`, `403`, `404`, `429`, `5xx`) o `null` en errores sin respuesta HTTP.
    - `userMessage` (`String`): mensaje amigable en español para mostrar en la UI.
    - `technicalDetail` (`String`): detalle técnico para consola (`DioExceptionType`, código HTTP, `error.code` y `error.message`).
    - `errorCode` (`String?`): código de negocio del API (`error.code`).
    - `consoleMessage` (`String`): formato estructurado para depuración en consola.
  - Subclases concretas:
    - `AuthException` (`401`, `403`, o `MISSING_API_KEY`).
    - `RateLimitException` (`429`).
    - `ServerException` (`400`, `404`, `5xx`, o respuestas con `"success": false`).
    - `NetworkException` (timeouts `connectTimeout` / `sendTimeout` / `receiveTimeout`, `connectionError`, `badCertificate`, `cancel`, fallos de transporte desconocidos).

### ADR-03: Cliente HTTP centralizado con interceptor (`DioClient`)
- **Archivo:** `lib/core/network/dio_client.dart`
- **Implementación:**
  - `baseUrl`: `https://footballdata.io/api/v1`
  - Timeouts configurados en **15 segundos** (`connectTimeout`, `receiveTimeout`, `sendTimeout`).
  - Headers por defecto: `Accept: application/json`, `Content-Type: application/json`.
  - Soporte opcional de inyección de `Dio` y `apiKeyProvider` en el constructor para facilitar pruebas unitarias sin acoplarlas a red real.
  - Interceptor `_FootballApiInterceptor`:
    1. **`onRequest`**: lee `FOOTBALL_API_KEY` vía `EnvConfig.footballApiKey` e inyecta `Authorization: Bearer <FOOTBALL_API_KEY>`. Si falla la lectura de la clave, rechaza con `AuthException` sin exponer secretos.
    2. **`onResponse`**: detecta payloads HTTP 2xx que contengan `{"success": false, "error": {"code": "...", "message": "..."}}`, registra el detalle en consola y rechaza con la `AppException` correspondiente.
    3. **`onError`**: imprime en consola mediante `debugPrint` el método, ruta, `statusCode`, `DioExceptionType` y detalle técnico del API; mapea la respuesta al tipo de `AppException` adecuado y la adjunta en `DioException.error`.
  - Método `DioClient.get<T>(...)` y utilitario `DioClient.extractAppException(DioException)` para que los datasources reciban directamente excepciones `AppException` tipadas.

### ADR-04: Bootstrap asíncrono e inyección de dependencias en `main.dart`
- **Archivo:** `lib/main.dart`
- **Implementación:**
  - `WidgetsFlutterBinding.ensureInitialized()` + `await dotenv.load(fileName: '.env')` antes de `runApp(...)`.
  - Instancia e inyecta la cadena `DioClient` -> `MatchesRemoteDatasourceImpl` -> `MatchesRepositoryImpl` -> `GetMatchesByDate` hacia `FootballMatchesApp` y su pantalla inicial `MatchesPage`.

### ADR-05: Gestión de estado y selección de fecha con `showDatePicker` en `MatchesPage` (HU-01 / HU-02)
- **Archivo:** `lib/features/matches/presentation/pages/matches_page.dart`
- **Implementación:**
  - **Estado persistido en `_MatchesPageState`:**
    - `_selectedDate` (`DateTime`): inicializada en `initState` con `widget.initialDate ?? DateTime.now()`.
    - `_matchesFuture` (`Future<List<MatchEntity>>`): almacenada en el estado (`initState`, selección de fecha, reintento y pull-to-refresh) y nunca recreada dentro de `build()` para evitar peticiones duplicadas.
    - `_hasSelectedCustomDate` (`bool`): indica si el usuario confirmó una fecha mediante el `DatePicker`, manteniendo compatibilidad estricta con el mensaje vacío inicial de HU-01 (`"No hay partidos programados para esta fecha"`) y el mensaje vacío tras selección de fecha de HU-02 (`"No hay Partidos Programados en esta fecha"`).
  - **Selector en el `AppBar`:** botón interactivo (`TextButton.icon` con `Key('date_selector_button')`, icono `Icons.calendar_today` y fecha formateada `YYYY-MM-DD`) que invoca `_selectDate()`.
  - **Reglas de `showDatePicker`:**
    - `firstDate`: `DateTime.now().subtract(const Duration(days: 30))`.
    - `lastDate`: `DateTime.now().add(const Duration(days: 30))`.
    - `initialDate`: `_selectedDate` (con resguardo defensivo de acotamiento a `[firstDate, lastDate]` solo si el cambio de día en el reloj dejara una fecha previa fuera de rango).
  - **Manejo del resultado:**
    - Si `pickedDate != null`: actualiza `_selectedDate = pickedDate`, marca `_hasSelectedCustomDate = true` y dispara `_matchesFuture = widget.getMatchesByDate(pickedDate)` (`GET /matches/date/{YYYY-MM-DD}`), transitando por los estados de carga, error, partidos agrupados por liga o estado vacío en `FutureBuilder`.
    - Si `pickedDate == null` (cancelación o cierre del diálogo): retorna inmediatamente sin ejecutar `setState` ni peticiones adicionales a la API, conservando la fecha y lista actuales intactas.

---

## 3. Contratos de Red (API Footballdata.io)

- **Base URL:** `https://footballdata.io/api/v1`
- **Autenticación:** Header HTTP `Authorization: Bearer <FOOTBALL_API_KEY>`
- **Timeouts:** `15s` conexión / `15s` recepción / `15s` envío.

### Endpoints previstos
| Endpoint | Método | Parámetros | Historia de Usuario | Estado |
| :--- | :---: | :--- | :--- | :--- |
| `/matches/date/{date}` | `GET` | `date` (`YYYY-MM-DD`) | HU-01, HU-02 | **Implementado** |
| `/matches/{match_id}` | `GET` | `match_id` | HU-03 | Pendiente |

### Formato de respuesta exitosa
```json
{
  "success": true,
  "data": {},
  "meta": {
    "plan": "free",
    "requests_used": 25,
    "requests_limit": 1000
  }
}
```

### Formato de respuesta de error soportado por el interceptor
```json
{
  "success": false,
  "error": {
    "code": "...",
    "message": "..."
  }
}
```

### Tabla de mapeo de errores HTTP / Red
| Código / Condición | Excepción generada | Registro en consola (`debugPrint`) | Mensaje UI (`userMessage`) |
| :--- | :--- | :--- | :--- |
| `400` | `ServerException` | `statusCode: 400`, `DioExceptionType`, `error.code`, `error.message` | Solicitud no válida |
| `401` | `AuthException` | `statusCode: 401`, `DioExceptionType`, `error.code`, `error.message` | No autorizado / API Key inválida |
| `403` | `AuthException` | `statusCode: 403`, `DioExceptionType`, `error.code`, `error.message` | Acceso denegado / plan sin permisos |
| `404` | `ServerException` | `statusCode: 404`, `DioExceptionType`, `error.code`, `error.message` | Información no encontrada |
| `429` | `RateLimitException` | `statusCode: 429`, `DioExceptionType`, `error.code`, `error.message` | Límite de peticiones excedido |
| `5xx` / otros HTTP | `ServerException` | `statusCode`, `DioExceptionType`, detalle API | Servicio no disponible temporalmente |
| Timeouts / Conexión / Cancel | `NetworkException` | `statusCode: N/A`, `DioExceptionType`, detalle error | Error de conexión o tiempo de espera |

---

## 4. Clases, Modelos y Componentes Creados

| Capa | Clase / Componente | Archivo | Responsabilidad | Estado |
| :--- | :--- | :--- | :--- | :--- |
| Config | `pubspec.yaml` | `pubspec.yaml` | Dependencias `dio`, `flutter_dotenv` y asset `.env` | Completado |
| Core / Config | `EnvConfig` | `lib/core/config/env_config.dart` | Lectura segura y validada de `FOOTBALL_API_KEY` | Completado |
| Core / Errors | `AppException`, `ServerException`, `NetworkException`, `RateLimitException`, `AuthException` | `lib/core/errors/exceptions.dart` | Jerarquía tipada de errores (HTTP, mensaje UI y detalle técnico) | Completado |
| Core / Network | `DioClient` | `lib/core/network/dio_client.dart` | Instancia `Dio`, timeouts 15s, Bearer auth, logging y mapeo de errores | Completado |
| Bootstrap | `FootballMatchesApp` | `lib/main.dart` | Carga `dotenv.load(fileName: '.env')` e inyecta dependencias hacia `MatchesPage` | Completado |
| Matches / Domain | `MatchEntity` | `lib/features/matches/domain/entities/match_entity.dart` | Entidad de partido con formato local de hora y marcador/`vs` | Completado |
| Matches / Domain | `MatchesRepository` | `lib/features/matches/domain/repositories/matches_repository.dart` | Contrato abstracto `getMatchesByDate(DateTime date)` | Completado |
| Matches / Domain | `GetMatchesByDate` | `lib/features/matches/domain/usecases/get_matches_by_date.dart` | Caso de uso para consultar partidos por fecha | Completado |
| Matches / Data | `MatchModel` | `lib/features/matches/data/models/match_model.dart` | Parseo defensivo de JSON de Footballdata.io a `MatchEntity` | Completado |
| Matches / Data | `MatchesRemoteDatasourceImpl` | `lib/features/matches/data/datasources/matches_remote_datasource.dart` | Consumo de `GET /matches/date/{YYYY-MM-DD}` mediante `DioClient` | Completado |
| Matches / Data | `MatchesRepositoryImpl` | `lib/features/matches/data/repositories/matches_repository_impl.dart` | Implementación de `MatchesRepository` conectando el datasource remoto | Completado |
| Matches / Presentation | `MatchesPage` | `lib/features/matches/presentation/pages/matches_page.dart` | Pantalla principal con `FutureBuilder`, agrupación por liga y selector `showDatePicker` (±30 días) | Completado |
| Matches / Presentation | `MatchCard` | `lib/features/matches/presentation/widgets/match_card.dart` | Tarjeta de partido con equipos, marcador/`vs`, estado y hora local | Completado |
| Tests | Core & Smoke Tests | `test/widget_test.dart` | 10 pruebas unitarias/widget de `EnvConfig`, `DioClient` y arranque | Completado |
| Tests | HU-01 Tests | `test/features/matches/matches_hu01_test.dart` | Pruebas de dominio, datos y presentación de HU-01 | Completado |
| Tests | HU-02 Tests | `test/features/matches/matches_hu02_test.dart` | Pruebas de widget para los 4 escenarios del `DatePicker` y manejo de error | Completado |

---

## 5. Estado de Implementación por Fase e Historia de Usuario

| Fase / HU | Descripción | Estado | Validación |
| :--- | :--- | :--- | :--- |
| **Fase 0: Core & Configuración** | `pubspec.yaml`, `EnvConfig`, `exceptions.dart`, `dio_client.dart`, `main.dart` | **Completado** | `flutter analyze` (0 issues) y `flutter test` OK |
| **HU-01** | Consulta automática de partidos del día actual agrupados por liga | **Completado** | `flutter analyze` y `matches_hu01_test.dart` OK |
| **HU-02** | Selección de fecha mediante `DatePicker` con rango dinámico ±30 días | **Completado** | `flutter analyze` y `matches_hu02_test.dart` OK |
| **HU-03** | Navegación (`Navigator.push`) y detalle completo del partido (`GET /matches/{match_id}`) | Pendiente | Lista para iniciar |

---

## 6. Contexto Preparado para HU-03

Con **HU-01** y **HU-02** completadas, `MatchCard` ya expone el callback opcional `onTap` y `MatchEntity` contiene el identificador `id` del encuentro, dejando listo el vertical slice de `matches` para incorporar en **HU-03**:
1. Extensión de `MatchesRemoteDatasource`, `MatchesRepository` y nuevo caso de uso `GetMatchDetail` consumiendo `GET /matches/{match_id}`.
2. Nueva pantalla de detalle (`MatchDetailPage`) con `FutureBuilder` y navegación imperativa mediante `Navigator.push` desde `MatchesPage` / `MatchCard`.
