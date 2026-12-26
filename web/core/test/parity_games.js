// Génère 20 parties complètes avec le moteur JS pour le test de parité Swift et Kotlin.
// Usage : deno run --allow-write --allow-read web/core/test/parity_games.js
// Sortie : ios/GoEngine/Tests/GoEngineTests/Resources/parity_games.json
//          android/GoEngine/src/test/resources/parity_games.json
//
// Chaque partie est jouée avec answer() à niveau fixe. À chaque tour, le coup
// produit par le JS est enregistré. Les tests Swift et Kotlin rejouent les mêmes
// positions et vérifient que chaque coup est identique.
import * as G from "../engine.js";

// Horloge factice : le temps ne s'écoule jamais, la recherche ne s'arrête
// que sur le nombre de playouts. Garantit le déterminisme JS <-> Swift et Kotlin.
G.setClock(() => 0);

const GAMES = 20;
const LEVEL = 0; // 300 playouts par coup — rapide tout en exercant tout le pipeline MCTS

const games = [];

for (let g = 0; g < GAMES; g++) {
  const seed = 1000 + g * 7919;
  const stones = g % 10; // 0 à 9 pierres de handicap
  const komi = stones > 0 ? 0.5 : 6.5;

  const moves = [];
  let passes = 0;
  let resignAt = -1;

  for (let n = 0; n < 200 && passes < 2; n++) {
    const req = { kind: "move", moves: [...moves], komi, level: LEVEL, stones, seed };
    const res = G.answer(req, false);

    if (res.resign) {
      resignAt = n;
      break;
    }

    const move = res.move;
    moves.push(move);
    if (move === G.PASS) passes++;
    else passes = 0;
  }

  games.push({ seed, level: LEVEL, stones, komi, moves, resignAt });
  console.error(`partie ${g + 1}/${GAMES} : seed=${seed} stones=${stones} coups=${moves.length} resign=${resignAt}`);
}

for (const dir of ["ios/GoEngine/Tests/GoEngineTests/Resources/", "android/GoEngine/src/test/resources/"]) {
  const outUrl = new URL(`../../../${dir}parity_games.json`, import.meta.url);
  await Deno.writeTextFile(outUrl, JSON.stringify({ games }));
  console.error(`OK : ${games.length} parties écrites dans ${outUrl.pathname}`);
}
