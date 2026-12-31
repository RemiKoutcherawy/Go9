# Go9 Android

Port Android du jeu de Go 9×9, avec un moteur Kotlin pur. L’application n’utilise aucun réseau et aucune bibliothèque.

## Google Play

https://play.google.com/store/apps/details?id=rk.go9

## Assistance
Une question ou un problème ? Ouvrez une [Pull request](https://github.com/RemiKoutcherawy/Go9/pulls).

## Compilation

Prérequis : JDK 17 et Android SDK 35. Configurer `ANDROID_HOME` ou `local.properties`. `gradle.properties` fixe le chemin du JDK dans `org.gradle.java.home` : l’adapter à sa machine. Puis :

```bash
cd android
./gradlew :Go9:assembleDebug
./gradlew :GoEngine:test
./gradlew :Go9:lintDebug
```

L’APK debug est produit dans `Go9/build/outputs/apk/debug/Go9-debug.apk`.

## Structure

- `GoEngine/` : module Kotlin/JVM sans dépendance runtime. Port direct de `../web/core/engine.js`, y compris RNG xorshift32, table Zobrist, règles, lecture tactique, analyse, MCTS, score japonais et `answer()`.
- `Go9/` : application Android, `applicationId = rk.go9`, nom `Go9`, minSdk 26, targetSdk/compileSdk 37.
- `MainActivity.kt` : flux de jeu, coups, passes, annulation, abandon, conseil, contestation et progression 12→3 kyu.
- `GobanView.kt` : goban Canvas dans le repère 520×520 du web, avec pierres, dernière pierre, mortes, territoires, seki et conseil.
- `EngineClient.kt` : exécuteur unique pour tous les appels état du moteur, identifiants de requêtes et annulation.
- `EngineProtocol.kt` : représentation JSON des requêtes `{ id, kind, moves, komi, level, stones, seed }` et des réponses du worker web.
- `Persistence.kt` : SharedPreferences JSON sous `go9.v3`, migration de `go9.v2` limitée aux réglages et statistiques.
- `Localization.kt` : français/anglais sélectionnable dans Options.

Le moteur conserve les variables scratch du JS et n’est donc pas thread-safe. Toutes les opérations qui l’utilisent, y compris `replay`, `play`, `wouldBeLegal`, `deadStones` et `territoryScore`, passent par le même exécuteur. Les réponses obsolètes sont ignorées et les recherches peuvent être annulées.

## Vérification

Les tests reprennent les blocs XCTest et les ressources JSON de référence. La parité couvre 20 parties et 796 coups avec zéro divergence. Le test d’annulation vérifie l’interruption d’une recherche.

## Différences assumées

- L’interface utilise des vues Android et des dialogues natifs au lieu du SVG et des `<dialog>` web. Le goban est mis à l’échelle pour phone et tablette ; il n’y a pas de curseur clavier ni de pierre fantôme au survol.
- La langue initiale est le français, comme sur iOS, alors que le web suit la langue du navigateur. La force par défaut est **Facile** sur les trois applications.
- Annuler pendant une réflexion interrompt la requête et annule le dernier coup du joueur, conformément à la contrainte d’annulation Android, alors que le web désactive ce bouton pendant la réflexion.
- Le délai minimal avant le coup de l’ordinateur est de 280 ms, contre 150 ms sur le web et iOS.
- Le téléphone reste en portrait. Les écrans `sw600dp` autorisent portrait et paysage sans recréer l’activité.
- La catégorie **Éducation** est à sélectionner dans Play Console : l’attribut Android `appCategory` ne possède pas de valeur `education`.
- L’URL d’icône externe fournie dans la demande renvoyait une 404. L’icône 1024×1024 déjà présente dans `ios/Go9` a donc été copiée sans modifier iOS.
- La sauvegarde utilise `commit()` pour garantir que chaque transition est persistée avant de rendre la main à l’UI.
