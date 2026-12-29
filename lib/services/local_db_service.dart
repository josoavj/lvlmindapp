import 'dart:convert';
import 'dart:math';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/user_profile.dart';
import 'key_store.dart';

/// Service de gestion de base de données locale avec Hive (chiffrée AES).
class LocalDbService {
  LocalDbService({KeyStore? keyStore})
      : _keyStore = keyStore ?? const SecureKeyStore();

  static const String _usersBoxName = 'users';
  static const String _sessionBoxName = 'session';
  static const String _currentUserKey = 'current_user';
  static const String _encryptionKeyName = 'hive_encryption_key';
  static const int _encryptionKeyLength = 32;

  final KeyStore _keyStore;

  late Box<Map> _usersBox;
  late Box<String> _sessionBox;

  /// Initialise la base de données.
  ///
  /// [directory] permet de choisir le dossier de stockage (utilisé par les
  /// tests). Sans valeur, le dossier de l'application est utilisé.
  Future<void> initialize({String? directory}) async {
    if (directory != null) {
      Hive.init(directory);
    } else {
      await Hive.initFlutter();
    }

    final storedKey = await _keyStore.read(_encryptionKeyName);
    final hasLegacyPlaintextBoxes = storedKey == null;
    final key =
        hasLegacyPlaintextBoxes ? _generateKey() : _decodeKey(storedKey);

    Map<dynamic, dynamic>? legacyUsers;
    Map<dynamic, dynamic>? legacySession;
    if (hasLegacyPlaintextBoxes) {
      // Version précédente : boîtes en clair. On lit les données, on supprime
      // les fichiers en clair, puis on les réécrit dans des boîtes chiffrées.
      legacyUsers = await _readPlaintextBox<Map>(_usersBoxName);
      legacySession = await _readPlaintextBox<String>(_sessionBoxName);
      await _deleteBoxIfExists(_usersBoxName);
      await _deleteBoxIfExists(_sessionBoxName);
      await _keyStore.write(_encryptionKeyName, base64.encode(key));
    }

    final cipher = HiveAesCipher(key);
    _usersBox =
        await Hive.openBox<Map>(_usersBoxName, encryptionCipher: cipher);
    _sessionBox =
        await Hive.openBox<String>(_sessionBoxName, encryptionCipher: cipher);

    if (legacyUsers != null) {
      await _usersBox.putAll(
        legacyUsers.map(
          (key, value) => MapEntry(key, Map<dynamic, dynamic>.from(value as Map)),
        ),
      );
    }
    if (legacySession != null) {
      await _sessionBox.putAll(Map<dynamic, String>.from(legacySession));
    }
  }

  List<int> _generateKey() {
    final random = Random.secure();
    return List<int>.generate(_encryptionKeyLength, (_) => random.nextInt(256));
  }

  List<int> _decodeKey(String storedKey) {
    final key = base64.decode(storedKey);
    if (key.length != _encryptionKeyLength) {
      throw StateError('Clé de chiffrement locale invalide');
    }
    return key;
  }

  Future<Map<dynamic, dynamic>?> _readPlaintextBox<T>(String name) async {
    if (!await Hive.boxExists(name)) {
      return null;
    }
    final box = await Hive.openBox<T>(name);
    final entries = <dynamic, dynamic>{
      for (final key in box.keys) key: box.get(key),
    };
    await box.close();
    return entries;
  }

  Future<void> _deleteBoxIfExists(String name) async {
    if (await Hive.boxExists(name)) {
      await Hive.deleteBoxFromDisk(name);
    }
  }

  /// Ajouter un utilisateur à la base de données
  Future<void> addUser(UserProfile user) async {
    final userMap = _userProfileToMap(user);
    await _usersBox.put(user.matricule, userMap);
  }

  /// Récupérer un utilisateur par matricule
  UserProfile? getUser(String matricule) {
    final userMap = _usersBox.get(matricule);
    if (userMap != null) {
      return _mapToUserProfile(userMap.cast<String, dynamic>());
    }
    return null;
  }

  /// Récupérer tous les utilisateurs
  List<UserProfile> getAllUsers() {
    return _usersBox.values
        .map((userMap) => _mapToUserProfile(userMap.cast<String, dynamic>()))
        .toList();
  }

  /// Vérifier si un utilisateur existe
  bool userExists(String matricule) {
    return _usersBox.containsKey(matricule);
  }

  /// Mettre à jour un utilisateur
  Future<void> updateUser(UserProfile user) async {
    if (!_usersBox.containsKey(user.matricule)) {
      throw Exception('Utilisateur non trouvé: ${user.matricule}');
    }
    final userMap = _userProfileToMap(user);
    await _usersBox.put(user.matricule, userMap);
  }

  /// Supprimer un utilisateur
  Future<void> deleteUser(String matricule) async {
    await _usersBox.delete(matricule);
  }

  /// Sauvegarder le matricule de l'utilisateur connecté.
  ///
  /// Seul le matricule est stocké : le profil est relu depuis la boîte users.
  Future<void> saveCurrentUser(UserProfile user) async {
    await _sessionBox.put(_currentUserKey, user.matricule);
  }

  /// Récupérer l'utilisateur actuel connecté
  UserProfile? getCurrentUser() {
    final sessionValue = _sessionBox.get(_currentUserKey);
    if (sessionValue == null) {
      return null;
    }
    if (sessionValue.startsWith('{')) {
      return _migrateLegacySession(sessionValue);
    }
    final user = getUser(sessionValue);
    if (user == null) {
      // Session orpheline : le compte n'existe plus.
      _sessionBox.delete(_currentUserKey);
      return null;
    }
    return user;
  }

  UserProfile? _migrateLegacySession(String json) {
    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      final matricule = map['matricule'] as String?;
      if (matricule == null) {
        _sessionBox.delete(_currentUserKey);
        return null;
      }
      final user = getUser(matricule);
      if (user == null) {
        _sessionBox.delete(_currentUserKey);
        return null;
      }
      _sessionBox.put(_currentUserKey, matricule);
      return user;
    } on FormatException {
      _sessionBox.delete(_currentUserKey);
      return null;
    }
  }

  /// Déconnecter l'utilisateur
  Future<void> logout() async {
    await _sessionBox.delete(_currentUserKey);
  }

  /// Vérifier si un utilisateur est connecté
  bool isUserLoggedIn() {
    return getCurrentUser() != null;
  }

  /// Nettoyer les données sensibles
  Future<void> clearAllData() async {
    await _usersBox.clear();
    await _sessionBox.clear();
  }

  /// Convertir UserProfile en Map
  Map<String, dynamic> _userProfileToMap(UserProfile user) {
    return {
      'username': user.username,
      'password': user.password, // Hache du mot de passe (jamais en clair)
      'name': user.name,
      'email': user.email,
      'status': user.status,
      'matricule': user.matricule,
      'establishment': user.establishment,
      'avatarPath': user.avatarPath,
    };
  }

  /// Convertir Map en UserProfile
  UserProfile _mapToUserProfile(Map<String, dynamic> map) {
    return UserProfile(
      username: map['username'] as String,
      password: map['password'] as String? ?? '',
      name: map['name'] as String,
      email: map['email'] as String,
      status: map['status'] as String,
      matricule: map['matricule'] as String,
      establishment: map['establishment'] as String,
      avatarPath: map['avatarPath'] as String,
    );
  }

  /// Chercher un utilisateur par email (sans tenir compte de la casse)
  UserProfile? getUserByEmail(String email) {
    final normalizedEmail = email.trim().toLowerCase();
    for (final userMap in _usersBox.values) {
      final user = _mapToUserProfile(userMap.cast<String, dynamic>());
      if (user.email.trim().toLowerCase() == normalizedEmail) {
        return user;
      }
    }
    return null;
  }

  /// Chercher un utilisateur par nom
  List<UserProfile> searchUsersByName(String query) {
    final lowerQuery = query.toLowerCase();
    return _usersBox.values
        .map((userMap) => _mapToUserProfile(userMap.cast<String, dynamic>()))
        .where((user) => user.name.toLowerCase().contains(lowerQuery))
        .toList();
  }

  /// Obtenir le nombre total d'utilisateurs
  int getUserCount() {
    return _usersBox.length;
  }

  /// Vérifier les stats de la base de données
  Map<String, dynamic> getDbStats() {
    return {
      'total_users': _usersBox.length,
      'is_user_logged_in': isUserLoggedIn(),
      'users_box_size': _usersBox.keys.length,
      'session_box_size': _sessionBox.keys.length,
    };
  }
}
