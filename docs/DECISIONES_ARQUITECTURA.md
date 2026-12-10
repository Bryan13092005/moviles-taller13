# Decisiones de Arquitectura — `football_matches_app`

> Documento vivo de decisiones técnicas, contratos de red, modelos y estado de avance por historia de usuario.

---

## 1. Arquitectura General y Stack Técnico

El proyecto sigue **Clean Architecture** combinada con **Vertical Slicing por feature**, separando la infraestructura transversal en `lib/core/` y cada funcionalidad de negocio en `lib/features/<feature>/` dividida en las capas `data`, `domain` y `presentation`.

### Stack definido (`SETUP.md` y `pubspec.yaml`)
- **Framework:** Flutter (Dart SDK `^3.14.0`).
- **Cliente HTTP:** `dio` (`^5.11.1`, compatible con el requisito `^5.7.0` de `SETUP.md`).
- **Variables de entorno:** `flutter_dotenv` (`^6.0.2`, compatible con el requisito `^5.2.1` de `SETUP.md`), cargando el asset `.env` (ignorado en `.gitignore`).
- **Navegación:** Imperativa nativa de Flutter mediante `Navigator.push` / `Navigator.pop`.
- **Gestión de estado asíncrono:** Nativa de Flutter mediante `FutureBuilder` (`ConnectionState.waiting`, `snapshot.hasError`, `snapshot.hasData`).

---

## 2. Decisiones Técnicas (ADRs)

### ADR-01: Gestión segura de variables de entorno (`EnvConfig`)
- **Archivo:** `lib/core/config/env_config.dart`
- **Decisión:** Encapsular la lectura de `FOOTBALL_API_KEY` en una clase dedicada `EnvConfig` respaldada por `flutter_dotenv`.
- **Justificación:** Evita accesos dispersos a `dotenv.env[...]` en toda la aplicación, valida de forma explícita que la clave exista y no esté vacía antes de enviar peticiones autenticadas, y nunca expone el valor real del secreto en logs ni mensajes de error hacia el usuario.

### ADR-02: Jerarquía de excepciones tipadas (`AppException`)
- **Archivo:** `lib/core/errors/exceptions.dart`
- **Decisión:** Definir una clase base sellada/abstracta `AppException` que implementa `Exception` con propiedades uniformes:
  - `statusCode` (`int?`): código HTTP recibido (`400`, `401`, `403`, `404`, `429`, `5xx`, o `null` en fallos de red/timeout).
  - `userMessage` (`String`): mensaje claro y amigable en español listo para renderizar en UI.
  - `technicalDetail` (`String`): detalle técnico para consola y depuración (tipo de error de Dio, código de negocio de la API, mensaje original).
  - `errorCode` (`String?`): código de error reportado por el payload JSON de Footballdata.io (`error.code`).
- **Subclases definidas:**
  - `AuthException`: errores `401` (API Key inválida/ausente) y `403` (sin permisos o plan insuficiente).
  - `RateLimitException`: error `429` (límite de peticiones excedido).
  - `ServerException`: errores `400`, `404`, `5xx`, respuestas malformadas o respuestas con `"success": false`.
  - `NetworkException`: timeouts (`connectionTimeout`, `sendTimeout`, `receiveTimeout`), sin conexión (`connectionError`), cancelaciones o errores de certificado/transporte.

### ADR-03: Configuración centralizada de red con `DioClient`
- **Archivo:** `lib/core/network/dio_client.dart`
- **Decisión:** Centralizar la instancia de `Dio` en `DioClient` con:
  - `baseUrl`: `https://footballdata.io/api/v1`
  - Timeouts uniformes de **15 segundos** (`connectTimeout`, `receiveTimeout`, `sendTimeout`).
  - Headers base `Accept: application/json` y `Content-Type: application/json`.
  - Interceptor dedicado que:
    1. Inyecta automáticamente `Authorization: Bearer <FOOTBALL_API_KEY>` en cada solicitud.
    2. Evalúa respuestas HTTP exitosas cuyo cuerpo JSON indique `"success": false` y las transforma en `AppException`.
    3. Intercepta `DioException`, imprime en consola (`debugPrint`) el detalle técnico (`statusCode`, `DioExceptionType`, método/ruta y `error.code`/`error.message` del API sin exponer el token) y mapea el fallo a la subclase correspondiente de `AppException`, adjuntándola en `DioException.error` (y ofreciendo un método utilitario `mapDioException` para la capa de datos).

### ADR-04: Inicialización asíncrona en `main.dart`
- **Archivo:** `lib/main.dart`
- **Decisión:** Ejecutar `WidgetsFlutterBinding.ensureInitialized()` y `await dotenv.load(fileName: '.env')` antes de invocar `runApp(...)`.
- **Justificación:** Garantiza que el binding de Flutter y las variables de entorno estén disponibles desde el primer frame, evitando condiciones de carrera cuando la pantalla inicial dispare la consulta automática de partidos en HU-01.

---

## 3. Contratos de Red (API Footballdata.io)

- **Base URL:** `https://footballdata.io/api/v1`
- **Autenticación:** `Authorization: Bearer <FOOTBALL_API_KEY>`
- **Timeouts:** 15s conexión / 15s recepción / 15s envío.

### Endpoints previstos
| Endpoint | Método | Parámetros | Historia de Usuario | Estado |
| :--- | :---: | :--- | :--- | :--- |
| `/matches/date/{date}` | `GET` | `date` en formato `YYYY-MM-DD` | HU-01, HU-02 | Pendiente |
| `/matches/{match_id}` | `GET` | `match_id` (identificador del partido) | HU-03 | Pendiente |

### Estructura de respuesta exitosa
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

### Estructura de respuesta de error
```json
{
  "success": false,
  "error": {
    "code": "...",
    "message": "..."
  }
}
```

### Mapeo de códigos HTTP a Excepciones
| Condición / HTTP | Excepción | Comportamiento esperado en UI |
| :--- | :--- | :--- |
| `400` | `ServerException` | Mensaje amigable de solicitud inválida. |
| `401` | `AuthException` | Mensaje amigable indicando error de autenticación / API Key. |
| `403` | `AuthException` | Mensaje amigable indicando acceso denegado o permisos insuficientes. |
| `404` | `ServerException` | Mensaje amigable indicando recurso no encontrado. |
| `429` | `RateLimitException` | Mensaje amigable indicando límite de peticiones alcanzado. |
| `5xx` / otros HTTP | `ServerException` | Mensaje amigable indicando indisponibilidad temporal del servidor. |
| Timeouts / Sin conexión | `NetworkException` | Mensaje amigable indicando fallo de conexión o tiempo de espera agotado. |

---

## 4. Modelos y Entidades Creados

> *Sin modelos de dominio/datos creados aún (fase actual: Core & Configuración).*

| Capa | Clase | Archivo | Descripción | Estado |
| :--- | :--- | :--- | :--- | :--- |
| Core / Config | `EnvConfig` | `lib/core/config/env_config.dart` | Lectura segura de `FOOTBALL_API_KEY` | En progreso |
| Core / Errors | `AppException`, `ServerException`, `NetworkException`, `RateLimitException`, `AuthException` | `lib/core/errors/exceptions.dart` | Excepciones tipadas con código HTTP, mensaje UI y detalle técnico | En progreso |
| Core / Network | `DioClient` | `lib/core/network/dio_client.dart` | Cliente HTTP configurado con interceptor de auth, logging y mapeo de errores | En progreso |

---

## 5. Estado de Implementación por Fase e Historia de Usuario

| Fase / HU | Descripción | Estado | Notas |
| :--- | :--- | :--- | :--- |
| **Fase 0: Core & Configuración** | `pubspec.yaml`, `EnvConfig`, `exceptions.dart`, `dio_client.dart`, `main.dart` | En progreso | Base transversal de arquitectura |
| **HU-01** | Consulta automática de partidos del día actual | Pendiente | Siguiente fase tras validar Core |
| **HU-02** | Selección de fecha mediante `DatePicker` (±30 días) | Pendiente | Depende de HU-01 |
| **HU-03** | Navegación y visualización del detalle completo de un partido | Pendiente | Depende de HU-01 |
