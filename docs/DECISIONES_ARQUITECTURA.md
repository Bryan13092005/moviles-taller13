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
  - Instancia e inyecta la cadena `DioClient` -> `MatchesRemoteDatasourceImpl` -> `MatchesRepositoryImpl` -> `GetMatchesByDate` y `GetMatchDetail` hacia `FootballMatchesApp` y su pantalla inicial `MatchesPage`.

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

### ADR-06: Navegación imperativa y detalle completo de partido (`MatchCard` / `MatchDetailPage`, HU-03)
- **Archivos:**
  - `lib/features/matches/domain/usecases/get_match_detail.dart`
  - `lib/features/matches/presentation/pages/match_detail_page.dart`
  - `lib/features/matches/presentation/widgets/match_card.dart`
- **Implementación:**
  - **Navegación desde `MatchCard`:** el `InkWell` de `MatchCard` conecta `onTap` por defecto a `Navigator.push(context, MaterialPageRoute(builder: (_) => MatchDetailPage(matchId: match.id, getMatchDetail: getMatchDetail)))`, permitiendo además sobrescribir `onTap` en caso de requerirse en otros contextos.
  - **Estado independiente en `MatchDetailPage`:** `MatchDetailPage` recibe `matchId` en el constructor (y opcionalmente `GetMatchDetail` para reutilizar la instancia inyectada desde `main.dart` o inyectar dobles en pruebas; si se omite, construye la cadena estándar respaldada por `DioClient`). Almacena `_matchDetailFuture` en `initState` vinculado a un `FutureBuilder<MatchEntity>` propio, evitando peticiones duplicadas durante rebuilds.
  - **Estados de UI y reintento:** maneja carga centrada (`CircularProgressIndicator`), errores amigables extrayendo `AppException.userMessage` con botón `Reintentar`, pull-to-refresh (`RefreshIndicator`) y vista completa del encuentro (equipos local y visitante, marcador o `'vs'`, estado, liga, país, fecha y hora convertidas a hora local mediante `MatchEntity.formattedLocalDate` y `MatchEntity.formattedLocalTime`).
  - **Renderizado condicional estricto:** las filas de jornada (`round`) y estadio (`venue`) se construyen dinámicamente únicamente cuando el valor no es `null` ni vacío tras `.trim()`. Los separadores (`Divider`) se intercalan exclusivamente entre filas visibles, garantizando ausencia total de errores de nulidad, separadores huérfanos o espacios vacíos cuando un partido pertenece a una fase sin jornadas o sin sede registrada.
  - **Conservación de estado en `MatchesPage`:** dado que `Navigator.push` mantiene montado el árbol de `MatchesPage` en la pila de navegación y `_matchesFuture` / `_selectedDate` residen en `_MatchesPageState`, al volver mediante el botón atrás del `AppBar` o el gesto/botón del sistema (`Navigator.pop`), `MatchesPage` conserva intactos `_selectedDate` y el listado cargado sin disparar peticiones adicionales.

### ADR-07: Esquema JSON real de Footballdata.io v1, parseo resiliente y cobertura multi-liga
- **Archivos:**
  - `lib/features/matches/domain/entities/match_entity.dart`
  - `lib/features/matches/domain/utils/league_priority.dart`
  - `lib/features/matches/data/models/match_model.dart`
  - `lib/features/matches/data/datasources/matches_remote_datasource.dart`
  - `lib/features/matches/presentation/pages/matches_page.dart`
- **Diagnóstico verificado en ejecución contra `https://footballdata.io/api/v1`:**
  1. **Equipos:** el API devuelve los nombres en `home_team.team_name` y `away_team.team_name` (además de `full_name` en `/matches/{match_id}`), no en `home_team.name`.
  2. **Fecha y hora de inicio:** el API devuelve `match_date` (`"YYYY-MM-DD HH:mm:ss"` en UTC) y `date_unix` (timestamp Unix en segundos). Anteriormente el modelo caía en `DateTime.now()`, mostrando la hora actual del sistema.
  3. **Estado, jornada, liga y estadio:** en listado usa `status` (`"complete"` / `"incomplete"`), `status_localized` (`"Finished"` / `"Scheduled"`), `game_week`, `league.competition_name` y `venue.stadium_name`; en detalle usa `league.league_name` y `venue.name`.
  4. **Paginación y cobertura de ligas:** el plan gratuito expone `meta.league_limit: 5` (Premier League, UEFA Champions League, UEFA Europa League, La Liga y World Cup) y pagina por defecto con `limit=50` (máximo `limit=100`).
- **Decisiones aplicadas:**
  - `MatchModel.fromJson` inspecciona de forma resiliente las claves reales de Footballdata.io v1 y variantes anidadas/planas (`home_team.team_name`, `home_team.name`, `home.name`, `home_team_name`, `home_name`, etc.), evitando placeholders genéricos siempre que exista un nombre válido en el JSON.
  - `_parseStartTimeUtc` busca en orden `kickoff`, `start_time`, `match_date`, `datetime`, `utc_date`, `date` + `time` y timestamps Unix (`date_unix`, `timestamp`) en segundos o milisegundos, convirtiendo a hora local con `.toLocal()`. **Nunca** usa `DateTime.now()` como fallback: cuando no existe hora válida, `MatchEntity.startTimeUtc` es `null` (o `hasStartTime == false`) y `formattedLocalTime` muestra `'--:--'`.
  - `MatchesRemoteDatasourceImpl` imprime en consola (`debugPrint`) el primer objeto JSON crudo de `GET /matches/date/{date}` y el JSON crudo de `GET /matches/{match_id}`, envía `queryParameters: {'limit': 100, 'page': 1}` (paginando si `meta.pagination.total_pages > 1`), y si el día trae menos de 3 ligas distintas consulta `GET /leagues` (con caché en memoria por instancia) para identificar las ligas principales disponibles y consultar sus partidos mediante `league_id`.
  - `LeaguePriority` ordena los grupos de ligas en `MatchesPage` priorizando arriba las competiciones más importantes (Champions League, Premier League, La Liga, Serie A, Bundesliga, Europa League, Ligue 1, World Cup, etc.) y mostrando el contador real de partidos por cada liga.

---

## 3. Contratos de Red (API Footballdata.io)

- **Base URL:** `https://footballdata.io/api/v1`
- **Autenticación:** Header HTTP `Authorization: Bearer <FOOTBALL_API_KEY>`
- **Timeouts:** `15s` conexión / `15s` recepción / `15s` envío.
- **Paginación:** `page=1&limit=100` (el API permite hasta `limit=100` por página; valor por defecto `50`).

### Endpoints consumidos
| Endpoint | Método | Parámetros | Historia de Usuario | Estado |
| :--- | :---: | :--- | :--- | :--- |
| `/matches/date/{date}` | `GET` | `date` (`YYYY-MM-DD`), `page` (`1`), `limit` (`100`), `league_id` (opcional) | HU-01, HU-02 | **Implementado** |
| `/leagues` | `GET` | `page` (`1`), `limit` (`100`) | Cobertura multi-liga | **Implementado** |
| `/matches/{match_id}` | `GET` | `match_id` | HU-03 | **Implementado** |

### Esquema JSON real verificado en `footballdata.io/api/v1`

#### 1. `GET /matches/date/{date}?page=1&limit=100`
```json
{
  "success": true,
  "data": {
    "date": "2026-12-12",
    "matches": [
      {
        "match_id": 740745773,
        "match_date": "2026-12-12 15:00:00",
        "date_unix": 1797087600,
        "status": "incomplete",
        "status_localized": "Scheduled",
        "round_id": 124461,
        "game_week": 15,
        "league": {
          "league_id": 15,
          "name": "England Premier League",
          "country": "England",
          "competition_name": "Premier League",
          "image": "https://footballdata.io/img/league/england-premier-league.png"
        },
        "home_team": {
          "team_id": 135,
          "team_name": "Liverpool",
          "team_logo": "https://footballdata.io/img/team/liverpool-fc.png"
        },
        "away_team": {
          "team_id": 193,
          "team_name": "Leeds United",
          "team_logo": "https://footballdata.io/img/team/leeds-united-fc.png"
        },
        "score": {
          "home": 0,
          "away": 0,
          "total_goals": 0,
          "halftime": { "home": 0, "away": 0, "total_goals": 0 },
          "second_half": { "home": 0, "away": 0, "total_goals": 0 }
        },
        "venue": {
          "stadium_name": "Anfield",
          "stadium_location": "..."
        }
      }
    ]
  },
  "meta": {
    "plan": "free",
    "requests_used": 22,
    "requests_limit": 1000,
    "requests_remaining": 978,
    "league_limit": 5,
    "pagination": {
      "page": 1,
      "limit": 100,
      "total": 8,
      "total_pages": 1
    },
    "filters": {
      "date": "2026-12-12",
      "league_id": null,
      "season_id": null,
      "status": null,
      "sort": "asc"
    }
  }
}
```

#### 2. `GET /matches/{match_id}` (diferencias clave frente al listado)
- `data` es el objeto directo del partido (sin envoltorio `data.matches`).
- `league` usa `league_name` (ej. `"Premier League"`) y `league_image` en lugar de `competition_name` / `image`.
- `home_team` / `away_team` incluyen `team_name`, `full_name`, `seo_slug` y `country`. **Nota importante:** este endpoint devuelve `team_logo` con el país antepuesto (ej. `/img/team/france-olympique-de-marseille.png`, que responde HTTP 404), mientras que la imagen real está alojada en `/img/team/{seo_slug}.png` (HTTP 200). `MatchModel` normaliza automáticamente esta URL usando `seo_slug`/`country` y `MatchCard` pasa además la URL del listado como `fallbackLogoUrl` a `MatchDetailPage` / `TeamLogo`.
- `venue` usa `name` (ej. `"Stadium of Light (Sunderland)"`) en lugar de `stadium_name`.
- Incluye campos extendidos adicionales (`stats`, `lineups`, `bench`, `head_to_head`, `xg`, `form`, `odds`, `probabilities`).

#### 3. `GET /leagues?page=1&limit=100`
```json
{
  "success": true,
  "data": [
    {
      "league_id": 15,
      "league_name": "Premier League",
      "country": "England",
      "seasons_available": 20,
      "earliest_season": 20072008,
      "latest_season": 20262027
    }
  ],
  "meta": {
    "plan": "free",
    "league_limit": 5
  }
}
```

### Mapa de claves verificadas (`JSON` -> `MatchEntity`)
| Campo `MatchEntity` | Clave real en `/matches/date/{date}` | Clave real en `/matches/{match_id}` | Variantes de respaldo soportadas |
| :--- | :--- | :--- | :--- |
| `id` | `match_id` | `match_id` | `id`, `matchId`, `fixture_id` |
| `homeTeam` | `home_team.team_name` | `home_team.team_name` / `full_name` | `home_team.name`, `home.name`, `home_team_name`, `home_name`, `teams.home.name` |
| `awayTeam` | `away_team.team_name` | `away_team.team_name` / `full_name` | `away_team.name`, `away.name`, `away_team_name`, `away_name`, `teams.away.name` |
| `homeTeamLogo` / `awayTeamLogo` | `home_team.team_logo` / `away_team.team_logo` | `home_team.team_logo` / `away_team.team_logo` | `logo`, `crest`, `image`, `badge`, `home_team_logo`, `away_team_logo` |
| `leagueLogo` | `league.image` | `league.league_image` | `league.logo`, `league.emblem`, `league_image`, `league_logo` |
| `startTimeUtc` | `match_date` (UTC) / `date_unix` | `match_date` (UTC) / `date_unix` | `kickoff`, `start_time`, `datetime`, `utc_date`, `date`+`time`, `timestamp` (sin fallback a `DateTime.now()`, UI muestra `--:--`) |
| `leagueName` | `league.competition_name` / `league.name` | `league.league_name` | `league_name`, `competition_name`, `league` (String) |
| `countryName` | `league.country` | `league.country` | `country.name`, `country_name`, `country` |
| `homeScore` / `awayScore` | `score.home` / `score.away` | `score.home` / `score.away` | `scores.home_score`, `home_score`, `goals`, `result` |
| `status` | `status_localized` (`"Scheduled"`/`"Finished"`) sobre `status` (`"incomplete"`/`"complete"`) | igual | `status.short`, `status.code`, `status` |
| `round` | `game_week` (`"Jornada N"`) | `game_week` | `round.name`, `round`, `matchday`, `stage` |
| `venue` | `venue.stadium_name` | `venue.name` | `stadium.name`, `venue_name`, `stadium_name` |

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
| Bootstrap | `FootballMatchesApp` | `lib/main.dart` | Carga `dotenv.load(fileName: '.env')` e inyecta `GetMatchesByDate` y `GetMatchDetail` hacia `MatchesPage` | Completado |
| Matches / Domain | `MatchEntity` | `lib/features/matches/domain/entities/match_entity.dart` | Entidad de partido con hora local nullable (`--:--` si falta), marcador/`vs` y soporte `INCOMPLETE` | Completado |
| Matches / Domain | `LeaguePriority` | `lib/features/matches/domain/utils/league_priority.dart` | Ranking de prioridad de competiciones principales para cobertura multi-liga y orden visual | Completado |
| Matches / Domain | `MatchesRepository` | `lib/features/matches/domain/repositories/matches_repository.dart` | Contrato abstracto `getMatchesByDate(DateTime date)` y `getMatchDetail(String matchId)` | Completado |
| Matches / Domain | `GetMatchesByDate` | `lib/features/matches/domain/usecases/get_matches_by_date.dart` | Caso de uso para consultar partidos por fecha | Completado |
| Matches / Domain | `GetMatchDetail` | `lib/features/matches/domain/usecases/get_match_detail.dart` | Caso de uso para consultar el detalle completo de un partido por `matchId` | Completado |
| Matches / Data | `MatchModel` | `lib/features/matches/data/models/match_model.dart` | Parseo resiliente del esquema real de Footballdata.io v1 (`team_name`, `match_date`, `date_unix`, etc.) | Completado |
| Matches / Data | `MatchesRemoteDatasourceImpl` | `lib/features/matches/data/datasources/matches_remote_datasource.dart` | Consumo paginado (`limit=100, page=1`) de `/matches/date/{date}`, `/leagues` y `/matches/{match_id}` con logging `debugPrint` | Completado |
| Matches / Data | `MatchesRepositoryImpl` | `lib/features/matches/data/repositories/matches_repository_impl.dart` | Implementación de `MatchesRepository` conectando el datasource remoto para listado y detalle | Completado |
| Matches / Presentation | `MatchesPage` | `lib/features/matches/presentation/pages/matches_page.dart` | Pantalla principal con `FutureBuilder`, agrupación ordenada por prioridad de liga, contador real, selector `showDatePicker` (±30 días) y conservación de estado tras `Navigator.pop` | Completado |
| Matches / Presentation | `TeamLogo` | `lib/features/matches/presentation/widgets/team_logo.dart` | Escudo reutilizable con carga por red (`Image.network`) y respaldo visual seguro ante carga/error | Completado |
| Matches / Presentation | `MatchCard` | `lib/features/matches/presentation/widgets/match_card.dart` | Tarjeta de partido con escudos, equipos, marcador/`vs`, hora local y navegación `Navigator.push` hacia `MatchDetailPage` | Completado |
| Matches / Presentation | `MatchDetailPage` | `lib/features/matches/presentation/pages/match_detail_page.dart` | Pantalla de detalle con `FutureBuilder` independiente, manejo de carga/error y renderizado condicional estricto de `round` y `venue` | Completado |
| Tests | Core & Smoke Tests | `test/widget_test.dart` | 10 pruebas unitarias/widget de `EnvConfig`, `DioClient` y arranque | Completado |
| Tests | HU-01 Tests | `test/features/matches/matches_hu01_test.dart` | Pruebas de dominio, datos y presentación de HU-01 | Completado |
| Tests | HU-02 Tests | `test/features/matches/matches_hu02_test.dart` | Pruebas de widget para los 4 escenarios del `DatePicker` y manejo de error | Completado |
| Tests | HU-03 Tests | `test/features/matches/matches_hu03_test.dart` | Pruebas de dominio/datos (`GET /matches/{match_id}`), navegación, detalle completo, conservación de estado al volver y omisión condicional de `round`/`venue` | Completado |

---

## 5. Estado de Implementación por Fase e Historia de Usuario

| Fase / HU | Descripción | Estado | Validación |
| :--- | :--- | :--- | :--- |
| **Fase 0: Core & Configuración** | `pubspec.yaml`, `EnvConfig`, `exceptions.dart`, `dio_client.dart`, `main.dart` | **Completado** | `flutter analyze` (0 issues) y `flutter test` OK |
| **HU-01** | Consulta automática de partidos del día actual agrupados por liga | **Completado** | `flutter analyze` y `matches_hu01_test.dart` OK |
| **HU-02** | Selección de fecha mediante `DatePicker` con rango dinámico ±30 días | **Completado** | `flutter analyze` y `matches_hu02_test.dart` OK |
| **HU-03** | Navegación (`Navigator.push`) y detalle completo del partido (`GET /matches/{match_id}`) | **Completado** | `flutter analyze` (0 issues) y `flutter test` OK |
| **Hotfix API v1** | Parseo real (`team_name`, `match_date`/`date_unix`, `--:--`), paginación `limit=100`, cobertura multi-liga (`/leagues`) y orden por prioridad | **Completado** | `flutter analyze` (0 issues) y `flutter test` OK |

---

## 6. Flujo Completo de Navegación y Endpoints Consumidos

```text
[Arranque: main.dart]
  └─ dotenv.load('.env')
  └─ DioClient -> MatchesRemoteDatasourceImpl -> MatchesRepositoryImpl
       ├─ GetMatchesByDate ──┐
       └─ GetMatchDetail ────┴─> FootballMatchesApp -> MatchesPage (Home)

[Pantalla Principal: MatchesPage]
  ├─ initState(): ejecuta GetMatchesByDate(_selectedDate = hoy)
  │    ├─ GET /matches/date/{YYYY-MM-DD}?limit=100&page=1  (Authorization: Bearer <FOOTBALL_API_KEY>)
  │    └─ Si hay < 3 ligas distintas: GET /leagues + GET /matches/date/{YYYY-MM-DD}?league_id={id}&limit=100&page=1
  ├─ Selector de fecha (AppBar -> showDatePicker, rango ±30 días):
  │    ├─ Confirmar fecha -> actualiza _selectedDate y ejecuta GET /matches/date/{YYYY-MM-DD}?limit=100&page=1
  │    └─ Cancelar        -> conserva _selectedDate y lista actual sin nuevas peticiones
  └─ Toque en MatchCard (onTap):
       └─ Navigator.push(MaterialPageRoute -> MatchDetailPage(matchId: match.id))

[Pantalla de Detalle: MatchDetailPage]
  ├─ initState(): ejecuta GetMatchDetail(matchId) mediante FutureBuilder independiente
  │    └─ GET /matches/{match_id}  (Authorization: Bearer <FOOTBALL_API_KEY>)
  ├─ Estados: CircularProgressIndicator | Error amigable + Reintentar | Detalle completo
  │    ├─ Equipos (local y visitante), marcador o 'vs', liga y país, fecha y hora local
  │    └─ Renderizado condicional estricto: 'round' (Jornada) y 'venue' (Estadio) omitidos si null/vacíos
  └─ Regreso (AppBar back / sistema -> Navigator.pop):
       └─ Retorna a MatchesPage conservando intactos _selectedDate y la lista previamente cargada
```
