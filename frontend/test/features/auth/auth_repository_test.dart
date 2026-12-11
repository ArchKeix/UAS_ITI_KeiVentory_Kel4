import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:keikaicraft_inventory/features/auth/data/auth_local_storage.dart';
import 'package:keikaicraft_inventory/features/auth/data/auth_repository.dart';
import 'package:keikaicraft_inventory/features/auth/data/mock_auth_repository.dart';
import 'package:keikaicraft_inventory/features/auth/domain/app_user.dart';
import 'package:keikaicraft_inventory/features/auth/domain/auth_validators.dart';
import 'package:keikaicraft_inventory/features/auth/domain/password_hasher.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Validasi input', () {
    test('username wajib dan memiliki aturan karakter', () {
      expect(AuthValidators.username(''), isNotNull);
      expect(AuthValidators.username('ab'), isNotNull);
      expect(AuthValidators.username('ada spasi'), isNotNull);
      expect(AuthValidators.username('ka!ic'), isNotNull);
      expect(AuthValidators.username('keikaicraft'), isNull);
      expect(AuthValidators.username('keika_01.b'), isNull);
    });

    test('password baru minimal 8 karakter, huruf dan angka', () {
      expect(AuthValidators.newPassword(''), isNotNull);
      expect(AuthValidators.newPassword('pendek1'), isNotNull);
      expect(AuthValidators.newPassword('tanpaangka'), isNotNull);
      expect(AuthValidators.newPassword('12345678'), isNotNull);
      expect(AuthValidators.newPassword('punya spasi1'), isNotNull);
      expect(AuthValidators.newPassword('baru1234'), isNull);
    });

    test('konfirmasi harus sama dan tidak boleh sama dengan lama', () {
      expect(AuthValidators.confirmPassword('', 'baru1234'), isNotNull);
      expect(AuthValidators.confirmPassword('beda1234', 'baru1234'), isNotNull);
      expect(AuthValidators.confirmPassword('baru1234', 'baru1234'), isNull);
      expect(
        AuthValidators.differentFromOld('keika123', 'keika123'),
        isNotNull,
      );
      expect(
        AuthValidators.differentFromOld('baru1234', 'keika123'),
        isNull,
      );
    });
  });

  group('Hash password', () {
    test('hash stabil dan verifikasi benar', () {
      final String hash = PasswordHasher.hash('keika123');
      expect(hash, isNot(equals('keika123')));
      expect(hash.length, 64);
      expect(PasswordHasher.verify(password: 'keika123', hash: hash), isTrue);
      expect(PasswordHasher.verify(password: 'salah', hash: hash), isFalse);
    });
  });

  group('Sesi dan autentikasi lokal', () {
    late MockAuthRepository repo;

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      repo = MockAuthRepository(
        storage: AuthLocalStorage(),
        networkDelay: Duration.zero,
      );
    });

    test('login benar membuat sesi yang bertahan', () async {
      expect(await repo.currentUser(), isNull);

      final AppUser user = await repo.login(
        username: 'keikaicraft',
        password: 'keika123',
      );
      expect(user.username, 'keikaicraft');

      // Simulasi aplikasi dibuka ulang: instance baru membaca sesi tersimpan.
      final MockAuthRepository restarted = MockAuthRepository(
        storage: AuthLocalStorage(),
        networkDelay: Duration.zero,
      );
      final AppUser? restored = await restarted.currentUser();
      expect(restored, isNotNull);
      expect(restored!.displayName, 'Keikaicraft');
    });

    test('login salah menolak dengan pesan jelas', () async {
      await expectLater(
        repo.login(username: 'keikaicraft', password: 'salahbanget'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('salah'),
          ),
        ),
      );
      expect(await repo.currentUser(), isNull);
    });

    test('logout menghapus sesi', () async {
      await repo.login(username: 'keikaicraft', password: 'keika123');
      await repo.logout();
      expect(await repo.currentUser(), isNull);
    });

    test('ganti password: lama harus benar, baru dipakai login', () async {
      await repo.login(username: 'keikaicraft', password: 'keika123');

      await expectLater(
        repo.changePassword(currentPassword: 'salah', newPassword: 'baru1234'),
        throwsA(isA<AuthException>()),
      );

      await repo.changePassword(
        currentPassword: 'keika123',
        newPassword: 'baru1234',
      );

      await repo.logout();
      await expectLater(
        repo.login(username: 'keikaicraft', password: 'keika123'),
        throwsA(isA<AuthException>()),
      );
      final AppUser user = await repo.login(
        username: 'keikaicraft',
        password: 'baru1234',
      );
      expect(user.username, 'keikaicraft');
    });
  });
}
