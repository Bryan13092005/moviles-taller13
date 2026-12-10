import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:football_matches_app/core/network/dio_client.dart';
import 'package:football_matches_app/features/matches/data/datasources/matches_remote_datasource.dart';
import 'package:football_matches_app/features/matches/data/repositories/matches_repository_impl.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_match_detail.dart';
import 'package:football_matches_app/features/matches/domain/usecases/get_matches_by_date.dart';
import 'package:football_matches_app/features/matches/presentation/pages/matches_page.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');

  final dioClient = DioClient();
  final remoteDatasource = MatchesRemoteDatasourceImpl(dioClient);
  final repository = MatchesRepositoryImpl(remoteDatasource);
  final getMatchesByDate = GetMatchesByDate(repository);
  final getMatchDetail = GetMatchDetail(repository);

  runApp(
    FootballMatchesApp(
      getMatchesByDate: getMatchesByDate,
      getMatchDetail: getMatchDetail,
    ),
  );
}

/// Punto de entrada raíz de `football_matches_app`.
class FootballMatchesApp extends StatelessWidget {
  const FootballMatchesApp({
    super.key,
    required this.getMatchesByDate,
    this.getMatchDetail,
    this.initialDate,
  });

  /// Caso de uso inyectado para la pantalla inicial de partidos.
  final GetMatchesByDate getMatchesByDate;

  /// Caso de uso inyectado para la pantalla de detalle de un partido.
  final GetMatchDetail? getMatchDetail;

  /// Fecha inicial opcional para pruebas o depuración.
  final DateTime? initialDate;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Football Matches',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B5E20)),
        useMaterial3: true,
      ),
      home: MatchesPage(
        getMatchesByDate: getMatchesByDate,
        getMatchDetail: getMatchDetail,
        initialDate: initialDate,
      ),
    );
  }
}
