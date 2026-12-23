# QLESS · Guichet

Application Flutter des agents de guichet du projet QLESS (file d'attente virtuelle pour les administrations, SUP'COM 2026-2027).
L'agent ouvre son guichet, appelle les citoyens et suit les files de son établissement en direct.

Elle partage sa base Firebase (`qless-41f86`) avec l'application des citoyens : https://github.com/Hamzascoding/QLESS. Un ticket pris par un citoyen apparaît ici aussitôt, et chaque appel ou clôture apparaît sur son téléphone.

## Fonctionnalités principales

- Connexion agent : un agent voit et modifie uniquement son établissement.
- Choix du guichet, ouverture et fermeture.
- File du guichet en direct (tous ses services).
- Appeler le suivant, commencer le service, clôturer, marquer absent (avec confirmation).
- Ouvrir ou fermer la file d'un service.
- Tableau de bord : personnes en attente, attente moyenne, guichets ouverts, détail par service et par guichet.
- Tickets des jours précédents passés « absent » automatiquement, guichets libérés.
- Français, arabe (droite à gauche) et anglais.

## Structure

| Fichier | Contenu |
|---|---|
| `lib/screens/` | Connexion, choix du guichet, écran du guichet, tableau de bord |
| `lib/guichet_service.dart` | Logique métier : files, appels, clôtures (transactions Firestore) |
| `lib/auth_service.dart` | Connexion et vérification du rôle `agent` |
| `lib/l10n.dart` | Traductions |
| `test/` | Tests unitaires |

## Prérequis

- Flutter 3.47 ou plus récent (Dart 3.13) : `flutter doctor` ne doit signaler aucune erreur pour Android.
- Android Studio (SDK Android) et un téléphone Android en débogage USB, ou un émulateur.
- Un compte agent : voir [Comptes de démonstration](#comptes-de-démonstration).

## Installer et lancer le frontend

```
git clone https://github.com/Hamzascoding/QLESS-guichet.git
cd QLESS-guichet
flutter pub get
flutter run
```

Tests et version à installer :

```
flutter test
flutter build apk --release
```

L'APK est créé dans `build/app/outputs/flutter-apk/app-release.apk`. Pour l'installer, le copier sur le téléphone, l'ouvrir et autoriser l'installation depuis cette source.

## Backend

Le backend est Firebase (Authentication et Cloud Firestore), déjà en ligne : rien n'est à démarrer. La configuration est dans le dépôt (`lib/firebase_options.dart`, `android/app/google-services.json`).

Les règles de sécurité (`firestore.rules`), le serveur de notifications push, le schéma de la base et les étapes d'installation du backend sont dans le dépôt des citoyens : [README de QLESS-citoyen](https://github.com/Hamzascoding/QLESS#readme).

## Comptes de démonstration

Les comptes agent ne se créent que depuis la console Firebase du projet. Ces deux comptes permettent d'essayer l'application :

| Établissement | E-mail | Mot de passe |
|---|---|---|
| Poste Lafayette | `guichet@test.com` | `guichet` |
| Hôpital Charles Nicolle | `guichet2@test.com` | `guichet` |

Côté citoyen, il suffit de créer un compte depuis l'application QLESS-citoyen.

## Créer un compte agent

1. Firebase console › Authentication : créer l'utilisateur (e-mail + mot de passe).
2. Firestore › `users/{uid de ce compte}` : `role: "agent"`, `etablissementId: "<id de l'établissement>"`.

Personne ne peut se donner ce rôle depuis une application : les règles de sécurité le refusent.

À la première connexion d'un agent, si l'établissement n'a aucun guichet, un guichet est créé pour chaque service actif.
