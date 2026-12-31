# Changelog

Tous les changements notables de ce projet sont documentés dans ce fichier.

Le format est basé sur [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
et ce projet adhère au [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

### Security
- Signe les builds release Android avec une clé dédiée lue dans `android/key.properties` ; le build release échoue sans cette configuration au lieu d'utiliser la clé de debug (`android/app/build.gradle`, `android/key.properties.example`).
- Déclare la permission `INTERNET` et des `<queries>` limitées à `tel`, `mailto`, `https` et `market` dans le manifest Android (`android/app/src/main/AndroidManifest.xml`).
- Remplace SHA256 par PBKDF2-HMAC-SHA256 avec sel aléatoire par utilisateur (`lib/utils/password_hasher.dart`).
- Chiffre les boîtes Hive avec AES et garde la clé dans le coffre du téléphone (`lib/services/local_db_service.dart`, `lib/services/key_store.dart`).
- Migre les anciennes bases en clair et les anciens hash SHA256 vers le nouveau format (`lib/services/local_db_service.dart`, `lib/services/enhanced_auth_service.dart`).
- Supprime la réinitialisation de mot de passe sans vérification (`lib/services/enhanced_auth_service.dart`).
- Supprime les comptes de test pré-chargés dans l'application (`lib/services/app_initialization_service.dart`).
- La session ne stocke plus que le matricule au lieu du profil complet (`lib/services/local_db_service.dart`).

### Added
- Podfile iOS avec cible minimum 13.0 (`ios/Podfile`).
- Modèle `android/key.properties.example` pour la signature release Android.
- L'inscription ouvre automatiquement la session (`lib/services/enhanced_auth_service.dart`).
- Validation du matricule, de l'email, du nom et du mot de passe dans le service d'authentification (`lib/services/enhanced_auth_service.dart`).

### Changed
- Build Android migré vers le Kotlin intégré d'AGP : plugin Kotlin retiré de `android/settings.gradle` et `android/app/build.gradle`, option `android.builtInKotlin=true` forcée dans `android/gradle.properties` pour que le migrator Flutter ne remette pas `false` ; supprime l'avertissement Flutter sur le plugin Kotlin.
- Identifiant de l'application passé de `com.example.lvlmindbeta` à `com.lvlmind.app` sur Android et iOS ; nom affiché `LevelMind` (`android/app/build.gradle`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `ios/Runner.xcodeproj/project.pbxproj`).
- `MainActivity.kt` déplacé dans le paquet `com.lvlmind.app` (`android/app/src/main/kotlin/com/lvlmind/app/MainActivity.kt`).
- Lien Play Store mis à jour vers `com.lvlmind.app` (`lib/screens/settings.dart`).
- Ajout de `LSApplicationQueriesSchemes` (`tel`, `mailto`) dans `ios/Runner/Info.plist`.
- `ios/Flutter/AppFrameworkInfo.plist` aligné sur iOS 13.0.
- `.gitignore` n'ignore plus `/ios/` pour suivre le Podfile.
- Retrait de la commande `sign` de `script/release.sh` ; la signature passe par Gradle.
- Mémoire Gradle portée à 4 Gio (`android/gradle.properties`) pour éviter le manque de mémoire de Jetifier (`JetifyTransform`) pendant le build.
- Mise à jour des plugins Android : AGP 9.3.1 et Kotlin 2.4.20 (`android/settings.gradle`), versions recommandées par Flutter 3.50.
- Migration du build Android vers le bloc `plugins` déclaratif (`android/settings.gradle`, `android/build.gradle`, `android/app/build.gradle`) avec AGP 9.1.1, Kotlin 2.4.10 et Gradle 9.5.0 (`android/gradle/wrapper/gradle-wrapper.properties`), requis par Flutter 3.50.
- Refuse un email déjà utilisé par un autre compte lors de la mise à jour du profil (`lib/services/enhanced_auth_service.dart`).
- Cible iOS minimum 13.0 pour flutter_secure_storage (`ios/Runner.xcodeproj/project.pbxproj`).

### Fixed
- Le profil n'affiche plus un chargement infini quand aucun utilisateur n'est connecté (`lib/pages/profile_page.dart`).

### Removed
- Fichier inutilisé `android/app/src/main/java/io/flutter/app/FlutterMultiDexApplication.java` (le manifeste utilise `android.app.Application`).
- Écrans de debug `hive_examples_screen.dart` et `login_page_with_hive.dart`.
- Données de test `lib/data/user_data.dart`.

---

## [1.0.0-beta.1] - 2025-11-29

### ✨ Ajouté

#### Authentification & Sécurité
- ✅ Système d'authentification complet avec hachage SHA256
- ✅ Inscription de nouveaux utilisateurs avec validation
- ✅ Connexion sécurisée avec vérification de mot de passe
- ✅ Récupération automatique de session au démarrage
- ✅ Déconnexion sécurisée avec suppression des données

#### Gestion Utilisateur
- ✅ Profil utilisateur avec affichage d'informations
- ✅ Modification des données personnelles
- ✅ Avatar utilisateur avec fallback
- ✅ État global de l'utilisateur via Provider (UserNotifier)
- ✅ Persistence automatique des données

#### Base de Données
- ✅ Intégration Hive pour stockage local
- ✅ Deux boxes: "users" (persistant) et "session" (temporaire)
- ✅ CRUD opérations complètes
- ✅ Migration automatique des données

#### Architecture & Code
- ✅ Architecture MVVM avec Provider
- ✅ Service Locator pattern (AppInitService)
- ✅ Séparation des préoccupations
- ✅ Code réutilisable et maintenable
- ✅ Gestion d'erreurs centralisée

#### UI/UX
- ✅ Écran de connexion avec validation
- ✅ Formulaire d'inscription complet
- ✅ Page de profil interactive
- ✅ Page d'édition de profil
- ✅ Navigation fluide avec animations
- ✅ Messages d'erreur clairs
- ✅ Thème sombre/clair support

#### Documentation
- ✅ README complet et à jour
- ✅ Architecture overview détaillée
- ✅ Guide de démarrage rapide
- ✅ Guide des tests avec exemples
- ✅ CHANGELOG détaillé

#### Tests
- ✅ 19 tests unitaires pour UserNotifier
- ✅ Tests de validation de formulaire
- ✅ Tests de sécurité des mots de passe
- ✅ Coverage reporting setup

### 🔧 Technique

**Dépendances Ajoutées:**
```
provider: ^6.1.5           # State management
hive: ^2.2.3               # Local database
hive_flutter: ^1.1.0       # Hive Flutter support
crypto: ^3.0.2             # Password hashing
shared_preferences: ^2.5.3 # Preferences
flutter_lints: ^6.0.0      # Code analysis
build_runner: ^2.4.0       # Code generation
hive_generator: ^2.0.0     # Hive generation
```

**Version info:**
- Flutter: ≥3.1.0 <4.0.0
- Dart: ≥3.1.0 <4.0.0

### 📱 Platforms Supportées

- ✅ **Android**: API 21+
- ✅ **iOS**: 12.0+
- 🚧 **Web**: En préparation
- 🚧 **Desktop**: En préparation

### 🧪 Tests

- Tests: **19 tests unitaires**
- Coverage: **~30% (en expansion)**
- Lint Errors: **0**
- Lint Warnings: **6 (info level)**

### 🔐 Sécurité

- ✅ Hachage SHA256 des mots de passe
- ✅ Validation stricte des entrées
- ✅ Pas de plaintext en mémoire
- ✅ Session isolée par utilisateur
- ✅ Protection contre les injections

**À améliorer:**
- [ ] Migrer vers bcrypt pour les mots de passe
- [ ] Ajouter AES encryption pour données sensibles
- [ ] Implémenter rate limiting sur les tentatives de login
- [ ] Ajouter 2FA support

### 🐛 Problèmes Connus

- Les données d'essai sont pré-chargées (à remplacer par API)
- Pas de backend API (prévu pour 1.0.0)
- Pas de synchronisation cloud
- Pas de notifications push

### 📝 Notes

Cette première version BETA se concentre sur la stabilité du système d'authentification et de gestion utilisateur. Les prochaines versions ajouteront des fonctionnalités plus avancées.

**Comptes de test:**
```
202301 / password123
202302 / password123
202303 / admin123
```

---

## [1.0.0-beta.2] - À Venir

### Planifié

#### Features
- [ ] API Backend integration
- [ ] Annonces et actualités
- [ ] Messagerie utilisateur
- [ ] Système de notifications push
- [ ] Téléchargement de fichiers hors-ligne

#### Améliorations
- [ ] Performance optimization
- [ ] Amélioration de l'UI/UX
- [ ] Support du offline-first
- [ ] Cache management

#### Sécurité
- [ ] Bcrypt password hashing
- [ ] AES encryption
- [ ] Rate limiting
- [ ] 2FA support

#### Tests
- [ ] Coverage > 80%
- [ ] Integration tests
- [ ] Performance tests
- [ ] Security tests

---

## [1.0.0-rc.1] - À Venir

### Focus Principal
- Stabilisation et bug fixes
- Performance optimization
- Documentation finale
- Préparation pour production

---

## [1.0.0] - À Venir

### Release Stable
- Production ready
- Full feature set
- Comprehensive documentation
- 1 year support

---

## [1.1.0] - À Venir (Q2 2026)

### Nouvelles Fonctionnalités
- Système d'évaluation
- Suivi de progression
- Intégration calendrier
- Exports PDF

---

## [2.0.0] - À Venir (Q4 2026)

### Breaking Changes
- Nouvelle architecture
- Système de plugins
- Scalability improvements

---

## Historique Détaillé

### Phase de Développement Initial

#### Message 1-4: Refactoring du Projet
- 40+ issues corrigées
- Tous les fichiers renommés en snake_case
- 60+ imports mis à jour
- Code deprecated supprimé

#### Message 5-7: Code Cleanup
- 4 fichiers utilitaires créés
- Constantes centralisées
- 40 → 4 flutter analyze issues

#### Message 8: Vérification Compte Management
- 19 tests unitaires créés
- Report détaillé généré
- Architecture validée

#### Message 9-10: Hive Integration
- LocalDbService créé
- EnhancedAuthService implémenté
- AppInitService (Singleton) setup
- Compilation vérifiée

#### Message 11: Système de Compte Complet
- RegistrationPage créée (360 lignes)
- UserNotifier provider (60 lignes)
- ProfilePage screen (350 lignes)
- LoginPage mise à jour
- main.dart avec MultiProvider
- Compilation: 0 erreurs

---

## Guide de Versioning

### Format Version

```
MAJEURE.MINEURE.CORRECTIF±METADATA

Exemple: 1.0.0-beta.1+build.1
```

### Rules

1. **MAJEURE**: Breaking changes (1.0.0 → 2.0.0)
2. **MINEURE**: Nouvelles features (1.0.0 → 1.1.0)
3. **CORRECTIF**: Bug fixes (1.0.0 → 1.0.1)
4. **PRE-RELEASE**: alpha, beta, rc (1.0.0-beta.1)
5. **BUILD**: Numéro de build (+build.1)

### Phases

```
1.0.0-alpha.1    → Développement initial
1.0.0-beta.1     → Testeurs internes  ← ACTUELLE
1.0.0-rc.1       → Testeurs externes
1.0.0             → Production
1.1.0             → Nouvelle mineure
2.0.0             → Breaking changes
```

---

## Contribution

Lors de la contribution, veuillez:

1. Décrire vos changements clairement
2. Ajouter un entry dans CHANGELOG
3. Respecter le versioning semantique
4. Mettre à jour les tests

---

## Ressources

- [Semantic Versioning](https://semver.org/)
- [Keep a Changelog](https://keepachangelog.com/)
- [Commits Conventionnels](https://www.conventionalcommits.org/)

---

**Last Updated**: 2025-11-29  
**Next Update**: After beta.2 release
