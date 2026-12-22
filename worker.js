import { answer } from "./engine.js";
onmessage = e => postMessage({ id: e.data.id, ...answer(e.data) });
