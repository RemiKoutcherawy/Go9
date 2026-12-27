# GoEngine — Port Swift du moteur de Go 9x9

Port fidèle de `../../web/core/engine.js` (740 lignes, JS pur, déterministe) en Swift.
Aucune dépendance externe, tout tourne sur l'appareil.

## Structure

```
ios/GoEngine/
├── Package.swift              # Swift Package Manager
├── Sources/GoEngine/
│   ├── Constants.swift        # Constantes, boardPoints, zobristTable, horloge
│   ├── Board.swift            # struct Board, pt/px/py
│   ├── Rules.swift            # countLibs, groupOf, removeGroup, play, wouldBeLegal, isEyeish, isSelfAtari
│   ├── Setup.swift            # makeRng (xorshift32), handicapStones, placeHandicap, replay
│   ├── LifeDeath.swift        # bensonAlive, sekiStones, deadStones
│   ├── Score.swift            # territoryScore (japonais), estimateScore
│   ├── Tactical.swift         # captureMove, escapeMove, tactical (échelles)
│   ├── Analyze.swift          # analyze (chaînes/armées/régions/yeux), suggest (coups motivés)
│   ├── FastBoard.swift        # Plateau en bitboards UInt128 : chaînes, libertés, atari, playoutMove
│   ├── MCTS.swift             # Arbre compact, search, estimateOwnership, CancelToken
│   ├── Genmove.swift          # genmove, urgentReply, safeUrgent, engineStrengths
│   └── API.swift              # answer(), levelSetup(), LEVEL_*
├── Tests/GoEngineTests/
│   ├── Block1Tests.swift      # Règles : capture, suicide, ko, handicap, parité zobristTable+RNG
│   ├── Block2Tests.swift      # Score, seki, Benson, échelles, armées, suggest
│   ├── Block3Tests.swift      # MCTS : genmove, abandon, passes, pierres mortes
│   ├── Block4Tests.swift      # API : levelSetup, answer (analyse/hint/move)
│   ├── ConcurrencyTests.swift # Annulation, recherches parallèles
│   ├── ParityTests.swift      # Parité JS <-> Swift : 20 parties, 796 coups, 0 divergence
│   └── Resources/
│       ├── zob_reference.json     # Table Zobrist de référence (générée par Deno)
│       ├── rng_reference.json     # Séquences RNG de référence (générées par Deno)
│       └── parity_games.json      # 20 parties JS de référence (générées par Deno)
└── README.md
```

## Utilisation

```swift
import GoEngine

// Coup de l'ordinateur
let req = AnswerRequest(
    kind: "move",
    moves: [pt(4, 4), pt(2, 2)],
    komi: 6.5,
    level: 4,
    seed: 3
)
let result = answer(req, quick: false)
// result = .move(GenmoveResult(move: ..., ownership: ..., ...))

// Analyse de position (ownership pour l'affichage du score)
let analyseReq = AnswerRequest(kind: "analyse", moves: [...], komi: 6.5, seed: 3)
let analyseResult = answer(analyseReq)
// analyseResult = .analyse(ownership: [Float])

// Configuration de niveau
let setup = levelSetup(0)  // LevelSetup(level: 0, kyu: 12, human: blackStone, stones: 4, komi: 0.5, ...)
```

## Tests

```bash
cd ios/GoEngine
swift test              # mode debug (lent pour les tests MCTS)
swift test -c release   # mode release (recommandé, ~6s pour tous les tests)
```

32 tests au total :
- **Bloc 1** (7 tests) : règles du Go, parité Zobrist (363 entrées) et RNG (10 graines × 20 appels)
- **Bloc 2** (7 tests) : score japonais, seki, Benson, échelles, analyse, suggestions
- **Bloc 3** (10 tests) : MCTS complet — genmove, abandon, gestion des passes, pierres mortes
- **Bloc 4** (5 tests) : API publique — levelSetup, answer (analyse/hint/move/handicap)
- **Concurrence** (2 tests) : annulation d'une recherche, recherches parallèles identiques aux séquentielles
- **Parité** (1 test) : 20 parties complètes rejouées, 796 coups comparés un par un avec le JS

## Régénérer les fichiers de référence

Depuis la racine du dépôt (met à jour les copies iOS et Android) :

```bash
# Tables Zobrist et RNG
deno run --allow-write --allow-read web/core/test/parity_dump.js

# 20 parties de parité (utilise setClock(() => 0) pour le déterminisme)
deno run --allow-write --allow-read web/core/test/parity_games.js
```

## Écarts assumés par rapport au JS

### 1. Recherche en bitboards

La recherche n'utilise pas `Board` mais `FastBoard` : pierres et libertés de chaque chaîne
sont des `UInt128` tenus à jour à chaque coup, avec un masque des pierres en atari.
L'arbre est un tableau compact où les enfants d'un nœud sont contigus.

**Impact** : environ 10 fois plus rapide dès quelques milliers de simulations. L'ordre des
coups, les tirages aléatoires et les calculs flottants sont identiques au JS.
Demande iOS 18 ou macOS 15.

### 2. Pas d'état global

Le JS utilise des variables de module (`mark`, `stack`, `lastLib`, `groupSize`...).
En Swift, `countLibs` retourne une valeur `Liberties` et le budget de lecture est un paramètre.

**Impact** : le moteur peut être appelé depuis plusieurs fils. Seule l'horloge `setClock`
est globale : elle ne doit être changée que par les tests. `CancelToken` interrompt une recherche.

### 3. Tri stable explicite dans genmove

JS utilise `Array.sort()` qui est stable depuis ES2019. Swift's `sorted()` n'est pas
garanti stable. Dans `genmove`, le tri des enfants par nombre de visites utilise
`enumerated()` + index comme critère de départage pour reproduire le tri stable JS.

**Impact** : aucun — le comportement est identique au JS.

### 4. `Board` en struct (value semantics) au lieu de class

En JS, `Board` est une classe mutable partagée par référence. En Swift, c'est une
struct à sémantique de valeur. `clone()` retourne `self` (copie automatique).
`copyFrom(_:)` et `play(_:_:)` utilisent `inout` pour muter le plateau.

**Impact** : aucun — la sémantique de copie est équivalente. Le code JS qui reposait
sur le partage par référence (ex: `scratch.copyFrom(b)`) est porté avec `inout`.

### 5. Types numériques

| JS | Swift | Note |
|----|-------|------|
| `Uint8Array` | `[UInt8]` | Plateau |
| `Int32Array` | `[Int32]` | Zobrist, hash |
| `Int16Array` | `[Int16]` | cid, aid, rid |
| `Float32Array` | `[Float]` | ownership (résultat search) |
| `number` (hash) | `Int32` | Hash Zobrist signé 32-bit |
| `Set<number>` (history) | `Set<Int32>` | Historique des hash |

L'ownership est exposé en `[Float]` (comme le `Float32Array` JS) dans `SearchResult`
et `GenmoveResult`, et converti en `[Double]` pour les fonctions de score
(`deadStones`, `territoryScore`) qui attendent des `Double` en JS.

### 6. Horloge injectable

`setClock(f)` en JS devient `setClock(_ f: @escaping () -> Double)` en Swift.
La variable `now` est une closure globale `() -> Double` (millisecondes).

**Impact** : aucun. Utilisé par les tests pour injecter une horloge factice
(`setClock { 0 }`) garantissant le déterminisme.

### 7. Gestion des optionnels

Les paramètres optionnels JS (`opts.komi ?? 0`, `opts.seed ?? 12345`, etc.) sont
portés avec des optionnels Swift et `??` (nil-coalescing). Les valeurs par défaut
sont identiques.

## Déterminisme

Le moteur est entièrement déterministe :
- RNG xorshift32 identique au JS (vérifié par `testRngParity`)
- Table Zobrist identique (vérifiée par `testZobristParity`, 363 entrées)
- Même ordre d'itération sur les points, directions, enfants
- Tri stable reproduit à l'identique
- Horloge injectable pour éliminer la variable temporelle

Le test de parité (`ParityTests`) valide 796 coups sur 20 parties complètes
avec 0 divergence entre JS et Swift.
