import { answer } from "../core/engine.js";
onmessage = e => postMessage({ id: e.data.id, ...answer(e.data) });
