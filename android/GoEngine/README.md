# GoEngine Kotlin

Module Kotlin/JVM pur, sans dépendance runtime, transcrivant `../../web/core/engine.js`.

```kotlin
val request = AnswerRequest(
    kind = "genmove",
    moves = listOf(pt(4, 4), pt(2, 2)),
    komi = 6.5,
    level = 4,
    stones = 0,
    seed = 3
)
val result = answer(request)
```

`AnswerRequest` porte aussi `id` et un `CancelToken` natif. `AnswerResult.Analyse` contient l’ownership et `AnswerResult.Move` contient le résultat de `genmove`. L’application expose ces valeurs en JSON avec `EngineProtocol.kt`.

Les tests se lancent depuis `android/` :

```bash
./gradlew :GoEngine:test
```

Ils couvrent les règles, le score, Benson, les échelles, les armées, les suggestions, MCTS, `levelSetup`, `answer`, l’annulation, Zobrist, le RNG et 796 coups de parité JS sur 20 parties.

Le moteur partage les variables scratch du JS. Ne pas l’appeler simultanément : utiliser le `EngineClient` de l’application ou un exécuteur unique externe.
