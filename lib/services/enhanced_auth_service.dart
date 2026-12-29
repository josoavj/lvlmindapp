import '../models/user_profile.dart';
import '../utils/auth_exceptions.dart';
import '../utils/password_hasher.dart';
import 'local_db_service.dart';

/// Service d'authentification avec gestion de base de données locale
class EnhancedAuthService {
  final LocalDbService _db;

  EnhancedAuthService({required LocalDbService db}) : _db = db;

  static const int _minPasswordLength = 8;
  static final RegExp _matriculeRegExp = RegExp(r'^[0-9]{6}$');
  static final RegExp _emailRegExp =
      RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');

  /// Hash factice utilisé pour égaliser le temps de réponse quand le compte
  /// n'existe pas.
  static final String _dummyHash = PasswordHasher.hash('dummy-password');

  /// Enregistrer un nouvel utilisateur et ouvrir sa session.
  Future<UserProfile> register({
    required String username,
    required String password,
    required String name,
    required String email,
    required String status,
    required String matricule,
    required String establishment,
    String avatarPath = 'assets/images/icons/avatar1.jpg',
  }) async {
    final normalizedMatricule = matricule.trim();
    final normalizedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();

    _validateMatricule(normalizedMatricule);
    _validateName(normalizedName);
    _validateEmail(normalizedEmail);
    _validatePassword(password);

    if (_db.userExists(normalizedMatricule)) {
      throw AuthException(
          'L\'utilisateur avec le matricule $normalizedMatricule existe déjà');
    }
    if (_db.getUserByEmail(normalizedEmail) != null) {
      throw AuthException('Un utilisateur avec cet email existe déjà');
    }

    final user = UserProfile(
      username: username.trim(),
      password: PasswordHasher.hash(password),
      name: normalizedName,
      email: normalizedEmail,
      status: status,
      matricule: normalizedMatricule,
      establishment: establishment,
      avatarPath: avatarPath,
    );

    await _db.addUser(user);
    await _db.saveCurrentUser(user);
    return user;
  }

  /// Connecter un utilisateur
  Future<UserProfile?> login(String matricule, String password) async {
    try {
      final normalizedMatricule = matricule.trim();
      final user = _db.getUser(normalizedMatricule);

      if (user == null) {
        PasswordHasher.verify(password, _dummyHash);
        throw AuthException(AuthError.invalidCredentials);
      }

      if (!PasswordHasher.verify(password, user.password)) {
        throw AuthException(AuthError.invalidCredentials);
      }

      var loggedUser = user;
      if (PasswordHasher.needsRehash(user.password)) {
        // Ancien hash SHA256 : on le remplace par du PBKDF2 salé.
        loggedUser = user.copyWith(password: PasswordHasher.hash(password));
        await _db.updateUser(loggedUser);
      }

      await _db.saveCurrentUser(loggedUser);
      return loggedUser;
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException(AuthError.connectionError);
    }
  }

  /// Récupérer l'utilisateur actuellement connecté
  UserProfile? getLoggedInUser() {
    return _db.getCurrentUser();
  }

  /// Déconnecter l'utilisateur
  Future<void> logout() async {
    await _db.logout();
  }

  /// Vérifier si un utilisateur est connecté
  bool isUserLoggedIn() {
    return _db.isUserLoggedIn();
  }

  /// Mettre à jour le profil de l'utilisateur
  Future<void> updateUserProfile({
    required String matricule,
    String? name,
    String? email,
    String? avatarPath,
    String? status,
  }) async {
    final user = _db.getUser(matricule);

    if (user == null) {
      throw AuthException(AuthError.noUserLoggedIn);
    }

    final normalizedName = name?.trim();
    if (normalizedName != null) {
      _validateName(normalizedName);
    }

    final normalizedEmail = email?.trim().toLowerCase();
    if (normalizedEmail != null) {
      _validateEmail(normalizedEmail);
      final existingUser = _db.getUserByEmail(normalizedEmail);
      if (existingUser != null && existingUser.matricule != user.matricule) {
        throw AuthException('Un utilisateur avec cet email existe déjà');
      }
    }

    final updatedUser = user.copyWith(
      name: normalizedName,
      email: normalizedEmail,
      avatarPath: avatarPath,
      status: status,
    );

    await _db.updateUser(updatedUser);
    await _db.saveCurrentUser(updatedUser);
  }

  /// Changer le mot de passe
  Future<void> changePassword({
    required String matricule,
    required String oldPassword,
    required String newPassword,
  }) async {
    final user = _db.getUser(matricule);

    if (user == null) {
      throw AuthException(AuthError.noUserLoggedIn);
    }

    if (!PasswordHasher.verify(oldPassword, user.password)) {
      throw AuthException('L\'ancien mot de passe est incorrect');
    }

    _validatePassword(newPassword);

    if (oldPassword == newPassword) {
      throw AuthException(
          'Le nouveau mot de passe doit être différent de l\'ancien');
    }

    final updatedUser = user.copyWith(
      password: PasswordHasher.hash(newPassword),
    );

    await _db.updateUser(updatedUser);
    await _db.saveCurrentUser(updatedUser);
  }

  /// Obtenir les stats de la base de données
  Map<String, dynamic> getDbStats() {
    return _db.getDbStats();
  }

  void _validateMatricule(String matricule) {
    if (!_matriculeRegExp.hasMatch(matricule)) {
      throw AuthException('Le matricule doit être un nombre de 6 chiffres');
    }
  }

  void _validateName(String name) {
    if (name.isEmpty) {
      throw AuthException('Le nom est requis');
    }
  }

  void _validateEmail(String email) {
    if (!_emailRegExp.hasMatch(email)) {
      throw AuthException('Email invalide');
    }
  }

  void _validatePassword(String password) {
    if (password.length < _minPasswordLength) {
      throw AuthException(
          'Le mot de passe doit contenir au moins $_minPasswordLength caractères');
    }
  }
}
