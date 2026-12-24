# Go9
Jeu de Go 9×9 contre l'ordinateur, pour iPhone et iPad.
Écrit en Swift et UIKit, interface en code, sans dépendance externe.

Vous jouez Noir. Le handicap s'ajuste après chaque partie : il baisse si vous gagnez et monte si vous perdez.
Tout se passe sur l'appareil, sans connexion.

## Publiée sur l'App Store
https://apps.apple.com/app/id6849912964

## Assistance
Une question ou un problème ? Écrivez à remi.koutcherawy@gmail.com
ou ouvrez un [ticket sur GitHub](https://github.com/RemiKoutcherawy/Go9/issues).

Go9 ne collecte aucune donnée : voir la [politique de confidentialité](CONFIDENTIALITE.md).

## Fonctions

- **Rang indicatif** de 6 kyu (5 pierres de handicap, komi 0,5) à 1 kyu (partie égale, komi 6,5). Cette échelle est propre à l'app.
- **Score estimé** pendant la partie, komi compris : +3 veut dire que Noir mène de 3 points.
- **Suggérer** : propose le coup que l'ordinateur jouerait à votre place.
- **Annuler** : revient à votre coup précédent, même après un abandon ou la fin de la partie.
- **Atari** : les pierres qui n'ont plus qu'une liberté sont cerclées de rouge.
- **Options** : montrer les territoires et les pierres mortes probables.

## Règles

Règles japonaises : territoire et prisonniers, ko simple, suicide interdit.
Après deux passes, les pierres mortes sont repérées et retirées automatiquement.

## Compiler

1. Ouvrir `Go9.xcodeproj` dans Xcode.
2. Dans *Signing & Capabilities*, choisir son équipe de développement.
3. Choisir un simulateur ou un appareil, puis lancer avec ⌘R.

Dans le simulateur, le réseau de neurones tourne sur le processeur seul ; sur un appareil, il peut utiliser le Neural Engine.

## Organisation du code

| Fichier | Rôle |
| --- | --- |
| `GoBoard.swift` | Plateau, règles et décompte |
| `GoEngine.swift` | Recherche arborescente Monte-Carlo (PUCT), et parties aléatoires en secours |
| `CoreMLEvaluator.swift` | Entrées et sorties du réseau KataGo |
| `BoardView.swift` | Dessin du goban et des pierres |
| `GameViewController.swift` | Écran de jeu |
| `AboutViewController.swift` | Écran « À propos » |
| `Go9x9.mlpackage` | Réseau 9×9 converti pour Core ML (environ 50 Mo) |

Les règles et le moteur ne dépendent pas de l'interface.

## Licence du réseau

Le réseau de neurones vient du projet [KataGo](https://github.com/lightvector/KataGo), de David J. Wu.
Sa licence est dans [KataGo-LICENSE.txt](Go9/KataGo-LICENSE.txt) et doit accompagner toute copie du réseau.
Go9 n'est pas affilié à KataGo.
