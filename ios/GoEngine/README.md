# GoEngine — Port Swift du moteur de Go 9x9

Port fidèle de `core/engine.js` (737 lignes, JS pur, déterministe) en Swift.
Aucune dépendance externe, tout tourne sur l'appareil.

## Structure

```
ios/GoEngine/
├── Package.swift              # Swift Package Manager
├── Sources/GoEngine/
│   ├── Constants.swift        # Constantes, POINTS, ZOB, état scratch global, horloge
│   ├── Board.swift            # struct Board, pt/px/py
│   ├── Rules.swift            # countLibs, groupOf, removeGroup, play, wouldBeLegal, isEyeish, isSelfAtari
│   ├── Setup.swift            # makeRng (xorshift32), HANDICAP, placeHandicap, replay
│   ├── LifeDeath.swift        # bensonAlive, sekiStones, deadStones
│   ├── Score.swift            # territoryScore (japonais), estimateScore
│   ├── Tactical.swift         # captureMove, escapeMove, tactical (échelles)
│   ├── Analyze.swift          # analyze (chaînes/armées/régions/yeux), suggest (coups motivés)
│   ├── MCTS.swift             # Node (arena), prior, expand, selectChild, search, playout
│   ├── Genmove.swift          # genmove, urgentReply, safeUrgent, STRENGTHS
│   └── API.swift              # answer(), levelSetup(), LEVEL_*
├── Tests/GoEngineTests/
│   ├── Block1Tests.swift      # Règles : capture, suicide, ko, handicap, parité ZOB+RNG
│   ├── Block2Tests.swift      # Score, seki, Benson, échelles, armées, suggest
│   ├── Block3Tests.swift      # MCTS : genmove, abandon, passes, pierres mortes
│   ├── Block4Tests.swift      # API : levelSetup, answer (analyse/hint/move)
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
let setup = levelSetup(0)  // LevelSetup(level: 0, kyu: 12, human: BLACK, stones: 4, komi: 0.5, ...)
```

## Tests

```bash
cd ios/GoEngine
swift test              # mode debug (lent pour les tests MCTS)
swift test -c release   # mode release (recommandé, ~45s pour tous les tests)
```

30 tests au total :
- **Bloc 1** (7 tests) : règles du Go, parité Zobrist (363 entrées) et RNG (10 graines × 20 appels)
- **Bloc 2** (7 tests) : score japonais, seki, Benson, échelles, analyse, suggestions
- **Bloc 3** (10 tests) : MCTS complet — genmove, abandon, gestion des passes, pierres mortes
- **Bloc 4** (5 tests) : API publique — levelSetup, answer (analyse/hint/move/handicap)
- **Parité** (1 test) : 20 parties complètes rejouées, 796 coups comparés un par un avec le JS

## Régénérer les fichiers de référence

```bash
# Tables Zobrist et RNG
deno run --allow-write --allow-read core/test/parity_dump.js

# 20 parties de parité (utilise setClock(() => 0) pour le déterminisme)
deno run --allow-write --allow-read core/test/parity_games.js
```

## Écarts assumés par rapport au JS

### 1. Pas de classe — arena [Node] pour l'arbre MCTS

En JS, `Node` est une classe avec références `parent`/`children`. En Swift, pour
respecter la contrainte « pas de classe », les nœuds sont stockés dans un tableau
`[Node]` et les relations parent/enfants utilisent des indices `Int`.

**Impact** : aucun sur le comportement. L'ordre d insertion des enfants, l'itération
et les calculs de sélection sont identiques.

### 2. Variables globales mutables avec `nonisolated(unsafe)`

Le JS utilise des variables de module pour l'état scratch (`mark`, `stack`, `stamp`,
`lastLib`, `groupSize`, `readBudget`, `tacBuf`) et l'horloge (`now`). Swift 6 interdit
les variables globales mutables non isolées. On utilise `nonisolated(unsafe)` pour
reproduire le même modèle.

**Impact** : comme en JS, le moteur n'est **pas thread-safe**. Les appels doivent être
sérialisés (une seule file d'exécution à la fois). C'est le même modèle de concurrence
que le JS original (mono-threadé).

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
| `Uint8Array` | `[UInt8]` | Plateau, amaf, own |
| `Int32Array` | `[Int32]` | Zobrist, hash |
| `Int16Array` | `[Int16]` | stack, cid, aid, rid |
| `Uint32Array` | `[UInt32]` | mark |
| `Float32Array` | `[Float]` | ownership (résultat search) |
| `Float64Array` | `[Double]` | ownSum |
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
