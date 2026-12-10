# Football Matches App — Stack, Dependencias y Arquitectura

Aplicación móvil en Flutter para consultar partidos de fútbol por fecha y visualizar el detalle de cada encuentro utilizando la API de **Footballdata.io**[cite: 1].

---

## 📦 Dependencias (`pubspec.yaml`)

```yaml
dependencies:
  flutter:
    sdk: flutter
  dio: ^5.7.0             # Cliente HTTP para peticiones REST, interceptores, headers y timeouts
  flutter_dotenv: ^5.2.1  # Carga segura de variables de entorno (.env) para la API Key
```

* **Navegación:** Nativa de Flutter mediante `Navigator.push` (navegación imperativa entre listado y detalle).
* **Manejo de estados asíncronos:** Nativo de Flutter mediante `FutureBuilder` (`ConnectionState.waiting`, `snapshot.hasError`, `snapshot.hasData`).

---

## 🌐 Configuración de la API (Footballdata.io)

* **Base URL:** `https://footballdata.io/api/v1`[cite: 1]
* **Autenticación:** Header HTTP `Authorization: Bearer <FOOTBALL_API_KEY>`[cite: 1]
* **Endpoints requeridos:**
  * **Partidos por fecha:** `GET /matches/date/{date}` (ejemplo: `/matches/date/2026-12-10`)[cite: 1]
  * **Detalle de partido por ID:** `GET /matches/{match_id}`[cite: 1]
* **Estructura de respuesta esperada:**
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
  ```[cite: 1]

---

## 🏗️ Arquitectura: Clean Architecture + Vertical Slicing

El proyecto divide las responsabilidades transversales en `core/` y agrupa cada funcionalidad en `features/` separada por capas (`data`, `domain`, `presentation`):

```text
lib/
├── core/
│   ├── config/
│   │   └── env_config.dart             # Lectura de FOOTBALL_API_KEY desde .env
│   ├── errors/
│   │   └── exceptions.dart             # Manejo de errores HTTP (401, 404, 429, timeouts)
│   └── network/
│       └── dio_client.dart             # Instancia configurada de Dio (BaseURL, Bearer Token, Timeouts)
│
├── features/
│   └── matches/                        # Vertical Slice: Gestión y consulta de partidos
│       ├── data/
│       │   ├── datasources/
│       │   │   └── matches_remote_datasource.dart  # Peticiones GET con Dio
│       │   ├── models/
│       │   │   └── match_model.dart                # Parseo JSON -> Entidad
│       │   └── repositories/
│       │       └── matches_repository_impl.dart    # Implementación del contrato
│       ├── domain/
│       │   ├── entities/
│       │   │   └── match_entity.dart               # Modelo puro de negocio
│       │   ├── repositories/
│       │   │   └── matches_repository.dart         # Contrato abstracto
│       │   └── usecases/
│       │       ├── get_matches_by_date.dart        # Caso de uso: lista por fecha
│       │       └── get_match_detail.dart           # Caso de uso: detalle por ID
│       └── presentation/
│           ├── pages/
│           │   ├── matches_page.dart               # Pantalla principal (FutureBuilder + selector de fecha)
│           │   └── match_detail_page.dart          # Pantalla detalle (FutureBuilder por match_id)
│           └── widgets/
│               └── match_card.dart                 # Tarjeta de partido con Navigator.push
│
└── main.dart                           # Inicialización de dotenv y punto de entrada
```