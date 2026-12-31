# Architecture — lvlmindapp

Application Flutter (Android / iOS) de cours en ligne. Le stockage est local : aucune API backend n'est utilisée.

## Couches

- **Présentation** : `lib/screens/`, `lib/pages/`, `lib/navigation/`, `lib/animations/`.
- **État** : `lib/providers/` (`UserNotifier`, `ThemeNotifier`).
- **Métier** : `lib/services/enhanced_auth_service.dart`, `lib/services/app_initialization_service.dart`.
- **Données** : `lib/services/local_db_service.dart`, `lib/services/key_store.dart`, `lib/models/`.
- **Utilitaires** : `lib/utils/` (validateurs, erreurs, hachage).

## Authentification et stockage local

- `EnhancedAuthService` valide les entrées (matricule à 6 chiffres, email, nom, mot de passe de 8 caractères minimum) et gère inscription, connexion, profil et changement de mot de passe. Il n'y a pas de réinitialisation de mot de passe sans vérification.
- Les mots de passe sont hachés par `PasswordHasher` avec PBKDF2-HMAC-SHA256, 100 000 itérations et un sel aléatoire de 16 octets. Format stocké : `pbkdf2_sha256$<itérations>$<sel>$<hash>`.
- Les anciens hash SHA256 sans sel restent vérifiables et sont remplacés par un hash PBKDF2 après une connexion réussie.
- `LocalDbService` ouvre les boîtes Hive `users` et `session` avec AES (`HiveAesCipher`). La clé de 32 octets est créée au premier lancement et rangée dans `KeyStore` (`SecureKeyStore` = Keystore Android / Keychain iOS).
- Au premier lancement de cette version, les anciennes boîtes en clair sont lues, supprimées puis réécrites dans des boîtes chiffrées.
- La boîte `session` ne contient que le matricule (`current_user`). Le profil est relu depuis `users`. Une session JSON de l'ancienne version est migrée à la lecture.
- Aucun compte n'est pré-chargé. L'inscription ouvre la session.

## Arborescence

```
lib/
├── main.dart
├── screens/        # écrans (login, registration, edit_profile, profs_details, settings...)
├── pages/          # home, profile, schedule, files
├── navigation/     # barre de navigation, transition
├── providers/      # UserNotifier, ThemeNotifier
├── services/       # auth, base locale, coffre de clé, initialisation
├── models/         # modèles et données statiques des cours
├── utils/          # validation, erreurs, hachage des mots de passe
├── animations/
└── constants/
```

## Configuration mobile

- Identifiant de l'application : `com.lvlmind.app` (Android `applicationId` et `namespace`, iOS `PRODUCT_BUNDLE_IDENTIFIER`, tests iOS `com.lvlmind.app.RunnerTests`). Nom affiché : LevelMind.
- Activité Android : `android/app/src/main/kotlin/com/lvlmind/app/MainActivity.kt` (paquet `com.lvlmind.app`).
- Manifest Android : permission `INTERNET` et bloc `<queries>` pour `tel`, `mailto`, `https` et `market`, requis par `url_launcher` sur Android 11+.
- Signature release Android : chargée depuis `android/key.properties` (modèle dans `android/key.properties.example`). Sans ce fichier, un build release s'arrête avec une erreur Gradle. Le fichier et le keystore ne sont pas versionnés.
- iOS : `ios/Podfile` cible iOS 13.0 minimum ; `LSApplicationQueriesSchemes` déclare `tel` et `mailto`. L'équipe de signature (`DEVELOPMENT_TEAM`) se choisit dans Xcode.
- `.gitignore` ne masque plus `ios/` pour que le `Podfile` et les fichiers iOS soient suivis.
- Build Android : `android/settings.gradle` charge les plugins de façon déclarative (`dev.flutter.flutter-plugin-loader`, AGP 9.3.1) et Gradle est en 9.5.0. `android/build.gradle` ne porte plus de bloc `buildscript`. Le Kotlin est compilé par le Kotlin intégré d'AGP (`android/app/build.gradle` configure `jvmTarget` 17), sans plugin Kotlin séparé. `android/gradle.properties` garde `android.builtInKotlin=true` (sinon le migrator Flutter réécrit `false`) et `android.newDsl=false`. Requis par Flutter 3.50.

## Recent structural changes

- 2026-12-31 · changed android/settings.gradle · AGP 9.1.1 vers 9.3.1 et Kotlin 2.4.10 vers 2.4.20, versions recommandées par Flutter 3.50
- 2026-12-31 · changed android/gradle.properties · mémoire Gradle portée à -Xmx4G pour Jetifier
- 2026-12-31 · changed android/settings.gradle, android/app/build.gradle, android/gradle.properties · migration vers le Kotlin intégré d'AGP (android.builtInKotlin=true), plugin Kotlin retiré

- 2026-12-29 · added lib/utils/password_hasher.dart · PBKDF2-HMAC-SHA256 avec sel et vérification de l'ancien format SHA256
- 2026-12-29 · added lib/services/key_store.dart · accès abstrait au coffre sécurisé pour la clé de chiffrement Hive
- 2026-12-29 · changed lib/services/local_db_service.dart · boîtes Hive chiffrées AES, migration du stockage en clair, session réduite au matricule
- 2026-12-29 · changed lib/services/enhanced_auth_service.dart · validation des entrées, migration des hash, suppression de resetPassword
- 2026-12-29 · removed lib/data/user_data.dart · plus de comptes de test pré-chargés
- 2026-12-29 · removed lib/screens/hive_examples_screen.dart · écran de debug supprimé
- 2026-12-29 · removed lib/screens/login_page_with_hive.dart · écran de debug supprimé
- 2026-12-31 · moved android/app/src/main/kotlin/com/example/lvlmindbeta/MainActivity.kt · paquet renommé en com.lvlmind.app
- 2026-12-31 · added android/key.properties.example · modèle de configuration de signature release Android
- 2026-12-31 · added ios/Podfile · dépendances iOS et cible minimum 13.0
- 2026-12-31 · changed android/app/src/main/AndroidManifest.xml · permission INTERNET, requêtes url_launcher, label LevelMind
- 2026-12-31 · changed .gitignore · /ios/ n'est plus ignoré
- 2026-12-31 · changed android/settings.gradle · plugins Gradle déclaratifs, AGP 9.1.1 et Kotlin 2.4.10
- 2026-12-31 · changed android/gradle/wrapper/gradle-wrapper.properties · Gradle 9.5.0 pour Flutter 3.50 et Java 25
- 2026-12-31 · removed android/app/src/main/java/io/flutter/app/FlutterMultiDexApplication.java · fichier hérité inutilisé, cassait la compilation
