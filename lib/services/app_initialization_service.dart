import 'package:material_ui/material_ui.dart';
import '../services/local_db_service.dart';
import '../services/enhanced_auth_service.dart';

/// Service d'initialisation de l'application
class AppInitializationService {
  static final AppInitializationService _instance =
      AppInitializationService._internal();

  late LocalDbService _localDbService;
  late EnhancedAuthService _authService;

  factory AppInitializationService() {
    return _instance;
  }

  AppInitializationService._internal();

  /// Initialiser l'application
  Future<void> initialize() async {
    WidgetsFlutterBinding.ensureInitialized();

    // 1. Initialiser la base de données locale
    _localDbService = LocalDbService();
    await _localDbService.initialize();

    // 2. Initialiser le service d'authentification
    _authService = EnhancedAuthService(db: _localDbService);

    debugPrint('✅ Application initialisée avec succès');
    _printDbStats();
  }

  /// Afficher les stats de la base de données
  void _printDbStats() {
    final stats = _authService.getDbStats();
    debugPrint('📊 Stats de la base de données:');
    debugPrint('   - Utilisateurs: ${stats['total_users']}');
    debugPrint('   - Utilisateur connecté: ${stats['is_user_logged_in']}');
  }

  /// Obtenir le service de base de données
  LocalDbService get localDbService => _localDbService;

  /// Obtenir le service d'authentification
  EnhancedAuthService get authService => _authService;

  /// Réinitialiser la base de données (pour debug)
  Future<void> resetDatabase() async {
    await _localDbService.clearAllData();
    debugPrint('🔄 Base de données réinitialisée');
  }
}

/// Instance globale pour l'accès facile
final appInit = AppInitializationService();
