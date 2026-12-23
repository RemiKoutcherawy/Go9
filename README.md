# go9x9

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://opensource.org/licenses/MIT)
[![Quality Gate Status](https://sonarcloud.io/api/project_badges/measure?project=RemiKoutcherawy_go9x9&metric=alert_status)](https://sonarcloud.io/project/overview?id=RemiKoutcherawy_go9x9)

Jeu de Go sur plateau 9×9 contre l'ordinateur, dans le navigateur, en règles japonaises. Le moteur est un moteur Monte-Carlo original écrit en JavaScript, sans dépendance.

## Lancer

Le projet utilise [Deno](https://deno.com) (`brew install deno` sur Mac). La page charge des modules ES et un Web Worker de type module : servez le dossier en HTTP plutôt que d'ouvrir `index.html` directement.

```bash
deno task serve
```

Puis ouvrez http://localhost:8080.

## Tests

```bash
deno task test
```

Les tests vérifient les règles (captures, ko, suicide, territoire, seki, vie inconditionnelle de Benson), les échelles, les armées et les coups motivés.

```bash
deno task strength 4
```

Mesure la vitesse du moteur et joue des parties de contrôle ; l'argument est le nombre de parties.

Un seul `engine.js`, module ES, sert au navigateur, au worker et aux tests.

## Règles

- Ko simple, suicide interdit, pas de superko
- Fin de partie après deux passes consécutives, avec repérage automatique des pierres mortes
- Score : territoire plus prisonniers, komi 6,5 par défaut
- Les points en seki ne comptent pour personne
- Une zone fermée par une seule couleur lui revient entière ; dans une zone encore ouverte, chaque point va au camp qui le possède nettement selon les simulations, les frontières disputées restent neutres. La case Score montre ainsi tous les territoires en cours de partie
- Après deux passes, une fenêtre montre le score ; en cas de désaccord, la partie reprend jusqu'aux deux passes suivantes

## Fichiers

| Fichier | Rôle |
|---|---|
| `core/engine.js` | Règles, recherche Monte-Carlo avec RAVE, estimation des territoires, pierres mortes, seki, score japonais, rejeu d'une partie et réponse aux requêtes de l'interface |
| `web/worker.js` | Exécute le moteur hors du fil principal ; sans worker, `app.js` appelle le même code avec des budgets réduits |
| `web/app.js` | Interface : goban SVG, boutons, options, statistiques, sauvegarde locale |
| `index.html` | Page et styles |
| `core/test/engine.test.js` | Tests du moteur |
| `core/test/app.test.js` | Tests de la sauvegarde, du rechargement et du worker |
| `core/test/strength.js` | Vitesse et parties de contrôle |
| `core/test/compare.js` | Comparaison avec et sans couche de connaissances |
| `deno.json` | Tâches Deno et import de `@std/assert` |

## Moteur

- Simulations orientées : captures, sorties d'atari, yeux protégés, auto-atari évité
- Arbre de recherche UCT avec AMAF/RAVE et connaissances a priori à la racine et au premier niveau
- Aux niveaux faibles, une capture sûre est jouée sauf si la recherche la juge nettement moins bonne ; ensuite, la recherche décide seule
- L'ordinateur abandonne seulement si la recherche et le score estimé donnent tous deux la partie perdue, après 30 coups joués
- Les simulations comptent à la japonaise, par rapport à la position de départ de la recherche : territoire plus prisonniers, de sorte que combler son propre territoire ne rapporte rien, comme au décompte final
- 17 niveaux, +2 après une victoire et -1 après une défaite : 1 à 8 avec handicap (9 à 2 pierres), 9 sans komi, puis 10 à 17 de 300 à 50 000 simulations par coup, 5 secondes au plus ; les plus faibles jouent avec une part de hasard. Les réglages sont dans `STRENGTHS` (`core/engine.js`)

## Couche de connaissances

Inspirée des principes publiés pour les programmes de Go classiques à base de connaissances, sans reprendre de code existant :

- Lecture tactique des chaînes de trois libertés ou moins : capture, échelle, défense, avec un budget de lecture borné
- Armées : chaînes reliées par deux libertés communes, par une diagonale non coupée, par un saut d'une case ou par un espace fermé partagé
- Espaces d'yeux et valeur de chaque espace, faux yeux, pierres adverses prises comptées dans l'espace
- Carte d'influence, potentiel de territoire et espace de fuite de chaque armée
- Statut de chaque armée : mort, probablement mort, instable, probablement vivant, vivant, vivant sans condition (Benson)
- Générateur de coups motivés : capture, échelle, sauvetage, connexion, coupe, point vital d'un œil, renfort, ouverture ; les échelles perdues sont pénalisées

Ces coups servent d'a priori à la recherche Monte-Carlo, à la racine et au premier niveau de l'arbre. Le bouton Conseil donne la raison du coup quand la couche en a une, et les chances estimées par la recherche (20 000 simulations, jamais d'abandon).

Pour mesurer l'apport de la couche, à nombre de simulations égal :

```bash
deno task compare 16 5
```

Arguments : nombre de parties, force (0 à 7), numéro de la première partie.
