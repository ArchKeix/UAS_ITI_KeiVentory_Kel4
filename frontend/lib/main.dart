import 'package:material_ui/material_ui.dart';

import 'app/home_router.dart';
import 'app/keikaicraft_app.dart';
import 'features/auth/application/auth_controller.dart';
import 'features/auth/data/api_auth_repository.dart';

/// Titik masuk aplikasi.
///
/// Backend API ditentukan saat build melalui `--dart-define=API_BASE_URL=...`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Halaman yang diminta URL dibaca sebelum kerangka web menormalkannya.
  final HomeDestination initialDestination = HomeDestination.fromLocation(
    Uri.base,
  );

  const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  final AuthController controller = AuthController(
    repository: ApiAuthRepository(baseUrl: apiBaseUrl),
  );

  runApp(
    KeikaicraftApp(
      controller: controller,
      initialDestination: initialDestination,
    ),
  );
}
