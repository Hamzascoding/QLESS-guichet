# QLESS · Guichet

Application Flutter des agents de guichet. Même base Firebase que QLESS-citoyen (projet `qless-41f86`).
Les règles de sécurité sont dans `QLESS-citoyen/firestore.rules`.

## Fonctions

- Connexion agent : `users/{uid}` doit avoir `role: "agent"` et `etablissementId`. Un agent voit uniquement son établissement.
- Choix du guichet, ouverture et fermeture.
- File du guichet en direct (tous ses services).
- Appeler le suivant, commencer le service, clôturer, marquer absent.
- Ouvrir ou fermer la file d'un service.
- Tableau de bord : personnes en attente, attente moyenne, guichets ouverts, détail par service et par guichet.

## Créer un compte agent

1. Firebase console › Authentication : créer l'utilisateur (e-mail + mot de passe).
2. Firestore › `users/{uid de ce compte}` : `role: "agent"`, `etablissementId: "<id de l'établissement>"`.

## Lancer

```
flutter pub get
flutter run
flutter test
```

Les services et les guichets viendront plus tard de l'API de chaque établissement. Pour l'instant, la source est Firestore.
