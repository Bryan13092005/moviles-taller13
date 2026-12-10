import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  runApp(const FootballMatchesApp());
}

/// Punto de entrada raíz de `football_matches_app`.
///
/// La pantalla inicial será reemplazada por `MatchesPage` en la fase HU-01.
class FootballMatchesApp extends StatelessWidget {
  const FootballMatchesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Football Matches',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B5E20)),
        useMaterial3: true,
      ),
      home: const _CoreBootstrapPlaceholderPage(),
    );
  }
}

class _CoreBootstrapPlaceholderPage extends StatelessWidget {
  const _CoreBootstrapPlaceholderPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Football Matches')),
      body: const Center(
        child: Text('Configuración Core lista. Próximo paso: HU-01.'),
      ),
    );
  }
}
