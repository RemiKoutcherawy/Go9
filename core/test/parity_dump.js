// Génère les fichiers de référence pour les tests de parité Swift.
// Usage : deno run --allow-write core/test/parity_dump.js
// Sortie : ios/GoEngine/Tests/GoEngineTests/Resources/zob_reference.json
//          ios/GoEngine/Tests/GoEngineTests/Resources/rng_reference.json
import * as G from "../engine.js";

// --- Table Zobrist ---
// On ne peut pas accéder directement à ZOB (non exporté), on le reconstruit à l'identique.
const SIZE = G.SIZE;
const ZOB = new Int32Array(SIZE * 3);
{
  let s = 0x9e3779b9;
  for (let i = 0; i < ZOB.length; i++) {
    s ^= s << 13; s ^= s >>> 17; s ^= s << 5;
    ZOB[i] = s;
  }
}

const outDir = new URL("../../ios/GoEngine/Tests/GoEngineTests/Resources/", import.meta.url);
await Deno.mkdir(outDir, { recursive: true });

await Deno.writeTextFile(
  new URL("zob_reference.json", outDir),
  JSON.stringify(Array.from(ZOB))
);
console.log(`zob_reference.json : ${ZOB.length} entrées`);

// --- Séquences RNG ---
const seeds = [0, 1, 3, 7, 11, 42, 12345, 0x5bd1e995, 0xFFFFFFFF, 0x9e3779b9];
const sequences = seeds.map(seed => {
  const rng = G.makeRng(seed);
  const seq = [];
  for (let i = 0; i < 20; i++) seq.push(rng());
  return seq;
});

await Deno.writeTextFile(
  new URL("rng_reference.json", outDir),
  JSON.stringify({ seeds, sequences })
);
console.log(`rng_reference.json : ${seeds.length} graines x 20 appels`);
