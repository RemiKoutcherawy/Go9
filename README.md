# Go9

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://opensource.org/licenses/MIT)
[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=RemiKoutcherawy_Go9&metric=alert_status)](https://sonarcloud.io/project/overview?id=RemiKoutcherawy_Go9)

Jeu de Go sur plateau 9×9 contre l'ordinateur, en règles japonaises.
Interface en français et en anglais. Tout se passe sur l'appareil, sans collecte de données.

| Dossier | Application | Détails |
| --- | --- | --- |
| `web/` | Navigateur, en JavaScript | moteur de référence dans `web/core/engine.js` |
| `ios/` | iPhone et iPad, en Swift (en cours de révision par Apple) | [README iOS](ios/README.md) |
| `android/` | Android, en Kotlin | [README Android](android/README.md) |

Les moteurs Swift et Kotlin sont des portages du moteur JavaScript. Leurs tests vérifient qu'ils jouent les mêmes coups.

## Lancer

**Web**, avec [Deno](https://deno.com), depuis la racine du dépôt :
1. Lancer `deno task serve`.
2. Ouvrir http://localhost:8080/web/.

**iOS**
1. Ouvrir `ios/Go9/Go9.xcodeproj` dans Xcode.
2. Dans *Signing & Capabilities*, choisir son équipe de développement.
3. Choisir un simulateur ou un appareil (iOS 18 minimum), puis lancer avec ⌘R.

**Android**
1. Ouvrir le dossier `android` dans Android Studio.
2. Dans `android/gradle.properties`, adapter `org.gradle.java.home` au chemin de son JDK 17.
3. Choisir un simulateur ou un appareil, puis lancer Go9.

## Tester

```bash
deno task test                                     # web
(cd ios/GoEngine && swift test -c release)         # moteur iOS
(cd android && ./gradlew :GoEngine:test)           # moteur Android
```

## Fonctions

- **Parcours** de 12 à 3 kyu : le niveau monte après une victoire et baisse après une défaite. Il fixe votre couleur et le handicap.
- **Passer** : fin de la partie si l'ordinateur passe aussi. Le score proposé peut être accepté ou contesté.
- **Annuler** : reprendre votre coup.
- **Abandon** : abandonner la partie.
- **Conseil** : propose un coup, avec sa raison et vos chances estimées.
- **Options** :
  - **Score** : affiche le score estimé et les territoires.
  - **Pierres mortes** : affiche les pierres mortes probables.
  - **Ordinateur** : force de l'ordinateur (Facile, Moyen ou Fort).
  - **Langue** : français ou anglais.

## Licence

[MIT](LICENSE)
