import 'package:material_ui/material_ui.dart';

import 'app/keikaicraft_app.dart';
import 'features/auth/application/auth_controller.dart';
import 'features/auth/data/auth_local_storage.dart';
import 'features/auth/data/mock_auth_repository.dart';

/// Titik masuk aplikasi.
///
/// Autentikasi memakai simulasi lokal (`MockAuthRepository` +
/// `shared_preferences`), tanpa backend Rust maupun database.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final AuthLocalStorage storage = AuthLocalStorage();
  final AuthController controller = AuthController(
    repository: MockAuthRepository(storage: storage),
  );

  runApp(KeikaicraftApp(controller: controller));
}
