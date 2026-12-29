import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:lvlmindbeta/models/user_profile.dart';
import 'package:lvlmindbeta/services/enhanced_auth_service.dart';
import 'package:lvlmindbeta/services/key_store.dart';
import 'package:lvlmindbeta/services/local_db_service.dart';
import 'package:lvlmindbeta/utils/auth_exceptions.dart';
import 'package:lvlmindbeta/utils/password_hasher.dart';

class _InMemoryKeyStore implements KeyStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }
}

void main() {
  late Directory tempDir;
  late _InMemoryKeyStore keyStore;
  late LocalDbService localDbService;
  late EnhancedAuthService authService;

  Future<void> openDatabase() async {
    localDbService = LocalDbService(keyStore: keyStore);
    await localDbService.initialize(directory: tempDir.path);
    authService = EnhancedAuthService(db: localDbService);
  }

  Future<UserProfile> registerDemoUser({
    String matricule = '202301',
    String name = 'Josoa Vonjiniaina',
    String email = 'josoa.vonjiniaina@example.com',
    String password = 'password123',
    String status = 'Étudiant',
  }) {
    return authService.register(
      username: matricule,
      password: password,
      name: name,
      email: email,
      status: status,
      matricule: matricule,
      establishment: 'Université d\'Antananarivo',
    );
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('lvlmind_test_');
    keyStore = _InMemoryKeyStore();
    await openDatabase();
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Inscription et connexion', () {
    test('L\'inscription crée le compte et ouvre la session', () async {
      final user = await registerDemoUser();

      expect(user.matricule, equals('202301'));
      expect(authService.getLoggedInUser()?.matricule, equals('202301'));
    });

    test('Login avec identifiants valides', () async {
      await registerDemoUser();
      await authService.logout();

      final user = await authService.login('202301', 'password123');

      expect(user, isNotNull);
      expect(user?.name, equals('Josoa Vonjiniaina'));
      expect(authService.getLoggedInUser()?.matricule, equals('202301'));
    });

    test('Login avec matricule inconnu échoue', () async {
      await expectLater(
        authService.login('999999', 'password123'),
        throwsA(isA<AuthException>()),
      );
    });

    test('Login avec mauvais mot de passe échoue', () async {
      await registerDemoUser();
      await authService.logout();

      await expectLater(
        authService.login('202301', 'wrongpassword'),
        throwsA(isA<AuthException>()),
      );
      expect(authService.getLoggedInUser(), isNull);
    });

    test('La déconnexion supprime la session', () async {
      await registerDemoUser();
      expect(authService.getLoggedInUser(), isNotNull);

      await authService.logout();

      expect(authService.getLoggedInUser(), isNull);
      expect(authService.isUserLoggedIn(), isFalse);
    });

    test('Refuse un matricule en double', () async {
      await registerDemoUser();

      await expectLater(
        registerDemoUser(email: 'autre@example.com'),
        throwsA(isA<AuthException>()),
      );
    });

    test('Refuse un email en double (sans tenir compte de la casse)', () async {
      await registerDemoUser();

      await expectLater(
        registerDemoUser(matricule: '202302', email: 'JOSOA.VONJINIaina@example.com'),
        throwsA(isA<AuthException>()),
      );
    });

    test('Refuse un matricule invalide', () async {
      await expectLater(
        registerDemoUser(matricule: '12345'),
        throwsA(isA<AuthException>()),
      );
    });

    test('Refuse un mot de passe trop court', () async {
      await expectLater(
        registerDemoUser(password: 'court'),
        throwsA(isA<AuthException>()),
      );
    });

    test('Refuse un email invalide', () async {
      await expectLater(
        registerDemoUser(email: 'pas-un-email'),
        throwsA(isA<AuthException>()),
      );
    });

    test('Refuse un nom vide', () async {
      await expectLater(
        registerDemoUser(name: '   '),
        throwsA(isA<AuthException>()),
      );
    });
  });

  group('Hachage des mots de passe', () {
    test('Le hash utilise PBKDF2 avec un sel', () async {
      final user = await registerDemoUser();

      expect(user.password, startsWith('pbkdf2_sha256\$'));
      expect(user.password.split(r'$').length, equals(4));
    });

    test('Deux comptes avec le même mot de passe ont des hash différents',
        () async {
      final first = await registerDemoUser();
      final second = await registerDemoUser(
        matricule: '202302',
        email: 'fana@example.com',
        name: 'Fanantenana Andriamaro',
      );

      expect(first.password, isNot(equals(second.password)));
    });

    test('Le mot de passe n\'est jamais stocké en clair', () async {
      await registerDemoUser();

      final stored = localDbService.getUser('202301');
      expect(stored?.password.contains('password123'), isFalse);
    });

    test('Un ancien hash SHA256 est migré après une connexion réussie',
        () async {
      final legacyHash = sha256.convert(utf8.encode('password123')).toString();
      await localDbService.addUser(UserProfile(
        username: '202301',
        password: legacyHash,
        name: 'Josoa Vonjiniaina',
        email: 'josoa.vonjiniaina@example.com',
        status: 'Étudiant',
        matricule: '202301',
        establishment: 'Université',
        avatarPath: 'assets/images/profil_placeholder.png',
      ));

      final user = await authService.login('202301', 'password123');

      expect(user, isNotNull);
      expect(user!.password, startsWith('pbkdf2_sha256\$'));
      expect(localDbService.getUser('202301')!.password, equals(user.password));

      await authService.logout();
      final secondLogin = await authService.login('202301', 'password123');
      expect(secondLogin, isNotNull);
    });

    test('Un mauvais mot de passe sur un ancien hash est refusé', () async {
      final legacyHash = sha256.convert(utf8.encode('password123')).toString();
      await localDbService.addUser(UserProfile(
        username: '202301',
        password: legacyHash,
        name: 'Josoa Vonjiniaina',
        email: 'josoa.vonjiniaina@example.com',
        status: 'Étudiant',
        matricule: '202301',
        establishment: 'Université',
        avatarPath: 'assets/images/profil_placeholder.png',
      ));

      await expectLater(
        authService.login('202301', 'mauvais'),
        throwsA(isA<AuthException>()),
      );
      expect(localDbService.getUser('202301')!.password, equals(legacyHash));
    });

    test('PasswordHasher vérifie un mot de passe et rejette un autre', () {
      final hash = PasswordHasher.hash('Secret123!');

      expect(PasswordHasher.verify('Secret123!', hash), isTrue);
      expect(PasswordHasher.verify('Secret124!', hash), isFalse);
      expect(PasswordHasher.verify('Secret123!', 'hash-invalide'), isFalse);
      expect(PasswordHasher.needsRehash(hash), isFalse);
    });
  });

  group('Chiffrement et migration de la base locale', () {
    test('Les données ne sont pas lisibles en clair sur le disque', () async {
      await registerDemoUser();

      final usersFile = File('${tempDir.path}/users.hive');
      final sessionFile = File('${tempDir.path}/session.hive');
      expect(usersFile.existsSync(), isTrue);
      expect(sessionFile.existsSync(), isTrue);

      final usersContent = latin1.decode(usersFile.readAsBytesSync());
      final sessionContent = latin1.decode(sessionFile.readAsBytesSync());
      expect(usersContent.contains('josoa.vonjiniaina@example.com'), isFalse);
      expect(usersContent.contains('Josoa Vonjiniaina'), isFalse);
      expect(sessionContent.contains('202301'), isFalse);
    });

    test('La clé de chiffrement est gardée hors de la base', () async {
      await registerDemoUser();

      expect(await keyStore.read('hive_encryption_key'), isNotNull);
      final usersContent =
          latin1.decode(File('${tempDir.path}/users.hive').readAsBytesSync());
      expect(usersContent.contains(keyStore.toString()), isFalse);
    });

    test('Les données survivent à une réouverture', () async {
      await registerDemoUser();
      await Hive.close();

      await openDatabase();

      expect(authService.getLoggedInUser()?.matricule, equals('202301'));
      final user = await authService.login('202301', 'password123');
      expect(user, isNotNull);
    });

    test('Une base en clair est migrée vers des boîtes chiffrées', () async {
      await Hive.close();
      final legacyDir =
          await Directory.systemTemp.createTemp('lvlmind_legacy_');
      addTearDown(() async {
        if (legacyDir.existsSync()) {
          await legacyDir.delete(recursive: true);
        }
      });

      final legacyHash =
          sha256.convert(utf8.encode('password123')).toString();
      final legacyUserMap = {
        'username': 'josoa',
        'password': legacyHash,
        'name': 'Josoa Vonjiniaina',
        'email': 'josoa.vonjiniaina@example.com',
        'status': 'Étudiant',
        'matricule': '202301',
        'establishment': 'Université',
        'avatarPath': 'assets/images/profil_placeholder.png',
      };
      Hive.init(legacyDir.path);
      final legacyUsers = await Hive.openBox<Map>('users');
      final legacySession = await Hive.openBox<String>('session');
      await legacyUsers.put('202301', legacyUserMap);
      await legacySession.put('current_user', jsonEncode(legacyUserMap));
      await Hive.close();

      final migratedKeyStore = _InMemoryKeyStore();
      final migratedDb = LocalDbService(keyStore: migratedKeyStore);
      await migratedDb.initialize(directory: legacyDir.path);
      final migratedAuth = EnhancedAuthService(db: migratedDb);

      expect(migratedAuth.getLoggedInUser()?.matricule, equals('202301'));
      expect(migratedAuth.getLoggedInUser()?.email,
          equals('josoa.vonjiniaina@example.com'));

      final user = await migratedAuth.login('202301', 'password123');
      expect(user, isNotNull);
      expect(user!.password, startsWith('pbkdf2_sha256\$'));
      expect(await migratedKeyStore.read('hive_encryption_key'), isNotNull);

      final usersContent = latin1
          .decode(File('${legacyDir.path}/users.hive').readAsBytesSync());
      expect(usersContent.contains('josoa.vonjiniaina@example.com'), isFalse);

      // Ferme Hive avant que addTearDown ne supprime le dossier temporaire.
      await Hive.close();
    });
  });

  group('Mise à jour du profil et mot de passe', () {
    test('Met à jour le nom et l\'email', () async {
      await registerDemoUser();

      await authService.updateUserProfile(
        matricule: '202301',
        name: 'Josoa Nouveau Nom',
        email: 'newemail@example.com',
      );

      final updatedUser = authService.getLoggedInUser();
      expect(updatedUser?.name, equals('Josoa Nouveau Nom'));
      expect(updatedUser?.email, equals('newemail@example.com'));
    });

    test('Refuse l\'email d\'un autre utilisateur', () async {
      await registerDemoUser();
      await registerDemoUser(
        matricule: '202302',
        email: 'fana@example.com',
        name: 'Fanantenana Andriamaro',
      );

      await expectLater(
        authService.updateUserProfile(
          matricule: '202301',
          email: 'fana@example.com',
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('Refuse un email invalide lors de la mise à jour', () async {
      await registerDemoUser();

      await expectLater(
        authService.updateUserProfile(
          matricule: '202301',
          email: 'invalide',
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('Lance une exception si matricule invalide', () async {
      await expectLater(
        authService.updateUserProfile(matricule: 'inconnu', name: 'Test'),
        throwsA(isA<AuthException>()),
      );
    });

    test('Les champs non fournis restent inchangés', () async {
      await registerDemoUser();

      await authService.updateUserProfile(
        matricule: '202301',
        name: 'Nouveau Nom',
      );

      final updatedUser = authService.getLoggedInUser();
      expect(updatedUser?.email, equals('josoa.vonjiniaina@example.com'));
    });

    test('Refuse un ancien mot de passe incorrect', () async {
      await registerDemoUser();

      await expectLater(
        authService.changePassword(
          matricule: '202301',
          oldPassword: 'mauvais',
          newPassword: 'NouveauPass123!',
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('Refuse un nouveau mot de passe trop court', () async {
      await registerDemoUser();

      await expectLater(
        authService.changePassword(
          matricule: '202301',
          oldPassword: 'password123',
          newPassword: 'court',
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('Change le mot de passe et invalide l\'ancien', () async {
      await registerDemoUser();

      await authService.changePassword(
        matricule: '202301',
        oldPassword: 'password123',
        newPassword: 'NouveauPass123!',
      );
      await authService.logout();

      await expectLater(
        authService.login('202301', 'password123'),
        throwsA(isA<AuthException>()),
      );
      final user = await authService.login('202301', 'NouveauPass123!');
      expect(user, isNotNull);
    });
  });

  group('Modèle UserProfile', () {
    test('UserProfile.copyWith crée une copie avec modifications', () {
      final user = UserProfile(
        username: 'josoa',
        password: 'password123',
        name: 'Josoa Vonjiniaina',
        email: 'josoa@example.com',
        status: 'Étudiant',
        matricule: '202301',
        establishment: 'Université',
        avatarPath: 'assets/avatar.png',
      );

      final updatedUser = user.copyWith(
        name: 'Josoa Nouveau',
        email: 'nouveau@example.com',
      );

      expect(updatedUser.name, equals('Josoa Nouveau'));
      expect(updatedUser.email, equals('nouveau@example.com'));
      expect(updatedUser.matricule, equals(user.matricule));
      expect(updatedUser.status, equals(user.status));
    });

    test('Sérialisation JSON - toJson et fromJson', () {
      final user = UserProfile(
        username: 'josoa',
        password: 'password123',
        name: 'Josoa Vonjiniaina',
        email: 'josoa@example.com',
        status: 'Étudiant',
        matricule: '202301',
        establishment: 'Université',
        avatarPath: 'assets/avatar.png',
      );

      final json = user.toJson();
      final fromJson = UserProfile.fromJson(json);

      expect(fromJson.username, equals(user.username));
      expect(fromJson.name, equals(user.name));
      expect(fromJson.email, equals(user.email));
      expect(fromJson.matricule, equals(user.matricule));
    });

    test('fromJson crée un utilisateur avec password vide', () {
      final json = {
        'username': 'josoa',
        'name': 'Josoa Vonjiniaina',
        'email': 'josoa@example.com',
        'status': 'Étudiant',
        'matricule': '202301',
        'establishment': 'Université',
        'avatarPath': 'assets/avatar.png',
      };

      final user = UserProfile.fromJson(json);
      expect(user.password, isEmpty);
    });
  });
}
