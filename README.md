# go9x9

Jeu de Go sur plateau 9×9 contre l'ordinateur, dans le navigateur, en règles japonaises. Le moteur est un moteur Monte-Carlo original écrit en JavaScript, sans dépendance.

## Lancer

La page utilise un Web Worker : servez le dossier en HTTP plutôt que d'ouvrir `index.html` directement.

```bash
npx http-server -p 8080
```

Puis ouvrez http://localhost:8080.

## Tests

```bash
npm test
```

Les tests vérifient les règles (captures, ko, suicide, territoire, seki, vie inconditionnelle de Benson), mesurent la vitesse du moteur et jouent quelques parties de contrôle. Le nombre de parties se passe en argument : `node test/engine.test.js 4`.

## Règles

- Ko simple, suicide interdit, pas de superko
- Fin de partie après deux passes consécutives, avec repérage automatique des pierres mortes
- Score : territoire plus prisonniers, komi 6,5 par défaut
- Les points en seki ne comptent pour personne
- En cas de désaccord sur le score, la partie reprend

## Fichiers

| Fichier | Rôle |
|---|---|
| `engine.js` | Règles, recherche Monte-Carlo avec RAVE, estimation des territoires, pierres mortes, seki, score japonais, SGF |
| `worker.js` | Exécute le moteur hors du fil principal |
| `app.js` | Interface : goban SVG, boutons, dialogues, statistiques, chargement et copie SGF |
| `index.html` | Page et styles |
| `test/engine.test.js` | Tests du moteur |

## Moteur

- Simulations orientées : captures, sorties d'atari, yeux protégés, auto-atari évité
- Arbre de recherche UCT avec AMAF/RAVE et connaissances a priori
- Les simulations comptent les points à la chinoise ; le décompte final suit les règles japonaises
- Force adaptative de 25 kyu à 6 dan : le nombre de simulations augmente avec le niveau, et les niveaux faibles jouent avec plus d'aléa

## Couche de connaissances

Inspirée des principes publiés pour les programmes de Go classiques à base de connaissances, sans reprendre de code existant :

- Lecture tactique des chaînes de trois libertés ou moins : capture, échelle, défense, avec un budget de lecture borné
- Armées : chaînes reliées par deux libertés communes, par une diagonale non coupée, par un saut d'une case ou par un espace fermé partagé
- Espaces d'yeux et valeur de chaque espace, faux yeux, pierres adverses prises comptées dans l'espace
- Carte d'influence, potentiel de territoire et espace de fuite de chaque armée
- Statut de chaque armée : mort, probablement mort, instable, probablement vivant, vivant, vivant sans condition (Benson)
- Générateur de coups motivés : capture, échelle, sauvetage, connexion, coupe, point vital d'un œil, renfort, ouverture ; les échelles perdues sont pénalisées

Ces coups servent d'a priori à la recherche Monte-Carlo à la racine et pour les réponses de l'adversaire. L'interface affiche la raison du coup de l'ordinateur et de l'indice, et l'état détaillé d'une armée quand on clique sur une pierre.

Pour mesurer l'apport de la couche, à nombre de simulations égal :

```bash
node test/compare.js 16 16
```

Arguments : nombre de parties, niveau (0 = 25 kyu), numéro de la première partie.
