# Go9

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=RemiKoutcherawy_Go9&metric=alert_status)](https://sonarcloud.io/project/overview?id=RemiKoutcherawy_Go9)

Jeu de Go 9×9 contre l'ordinateur, pour iPhone et iPad (iOS 18 ou plus récent).
Écrit en Swift et UIKit, interface en code, sans dépendance externe.
Interface en français et en anglais.

Le handicap s'ajuste après chaque partie : il baisse si vous gagnez et monte si vous perdez.
Tout se passe sur l'appareil, sans connexion.

## Disponible sur l'App Store
https://apps.apple.com/app/id6849912964

## Assistance
Une question ou un problème ? Écrivez à remi.koutcherawy@gmail.com
ou ouvrez un [ticket sur GitHub](https://github.com/RemiKoutcherawy/Go9/issues).

Go9 ne collecte aucune donnée : voir la [politique de confidentialité](CONFIDENTIALITE.md)
et la [page d'assistance](AppStore/assistance.md).

Vidéos : [début de partie](https://cdn.jsdelivr.net/gh/RemiKoutcherawy/Go9@main/AppStore/Debut.mp4) et [fin de partie](https://cdn.jsdelivr.net/gh/RemiKoutcherawy/Go9@main/AppStore/Fin.mp4).

## Fonctions

- **Parcours indicatif** de 12 kyu à 3 kyu, sur 10 niveaux. Vous jouez Noir de 12 à 8 kyu
  (4 à 0 pierres de handicap, komi 0,5 avec handicap, 6,5 à partie égale), puis Blanc de 7 à 3 kyu
  (l'ordinateur reçoit alors 0 à 4 pierres). Cette échelle est propre à l'app.
- **Force de l'ordinateur** réglable dans les options : Facile (par défaut), Moyen ou Fort,
  indépendamment du niveau.
- **Score estimé** en option pendant la partie, komi compris : « Score : Noir 12,5, Blanc 9. »
- **Conseil** : propose un coup, avec sa motivation et vos chances estimées.
- **Annuler** : revient à votre coup précédent, pendant la partie.
- **Passer**, **Abandon** et **Partie suivante**.
- **Options** : score, territoires et pierres mortes probables (croix rouge), langue, statistiques.
- **Sauvegarde locale** : la partie en cours et les réglages sont conservés et repris au lancement.

## Règles

Règles japonaises : territoire et prisonniers, ko simple, suicide interdit.
Après deux passes, les pierres mortes probables sont repérées et un dialogue de score
(territoire, prisonniers, komi, total) s'ouvre : vous pouvez l'accepter ou le contester
pour continuer la partie.

## Compiler

1. Garder les dossiers `Go9/` et `GoEngine/` côte à côte : le projet Xcode référence
   le package local `../GoEngine`.
2. Ouvrir `Go9/Go9.xcodeproj` dans Xcode.
3. Dans *Signing & Capabilities*, choisir son équipe de développement.
4. Choisir un simulateur ou un appareil (iOS 18 minimum), puis lancer avec ⌘R.

Tests du moteur : `cd GoEngine && swift test -c release`.

## Organisation du code

| Fichier | Rôle |
| --- | --- |
| `Go9/Go9.xcodeproj` | Projet Xcode de l'app |
| `Go9/Go9/GameViewController.swift` | Écran de jeu et déroulement de la partie |
| `Go9/Go9/GobanView.swift` | Dessin du goban, des pierres et des marqueurs |
| `Go9/Go9/GameState.swift` | État de la partie, préférences et statistiques |
| `Go9/Go9/EngineClient.swift` | Appels au moteur sur une file dédiée |
| `Go9/Go9/OptionsViewController.swift` | Écran d'options |
| `Go9/Go9/ScoreViewController.swift` | Dialogue de score de fin de partie |
| `Go9/Go9/Localization.swift` | Textes de l'interface en français et en anglais |
| `Go9/Go9/Persistence.swift` | Sauvegarde locale (UserDefaults) |
| `GoEngine/` | Moteur en Swift pur (package SPM) : règles, score, recherche Monte-Carlo sur bitboards, et ses tests — voir `GoEngine/README.md` |
| `AppStore/` | Assistance, confidentialité et vidéos de présentation |

Le moteur ne dépend pas de l'interface. L'app n'embarque aucun réseau de neurones :
toute la force de jeu vient de la recherche Monte-Carlo, exécutée sur l'appareil.
