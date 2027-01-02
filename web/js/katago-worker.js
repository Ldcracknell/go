import createModule from "../engine/katago.mjs";
import { Engine } from "./engine.js";

// Runs the engine away from the page. Requests are { id, game, method, options }, answered in order
// with { id, result } or { id, error }. { cancel: game } abandons every request up to that game.

let engine;
let queue = Promise.resolve();
let runningGame = 0;
let cancelledGame = 0;

async function readModel(name) {
  const response = await fetch(new URL(`../models/${name}`, import.meta.url));
  if (!response.ok) throw new Error(`Could not load ${name} (${response.status}).`);
  return new Uint8Array(await response.arrayBuffer());
}

async function handle({ id, game, method, options }) {
  try {
    if (game <= cancelledGame) throw new Error("Cancelled.");
    engine ??= await Engine.create(createModule, readModel);
    if (game <= cancelledGame) throw new Error("Cancelled.");
    runningGame = game;
    postMessage({ id, result: await engine[method](options) });
  } catch (error) {
    postMessage({ id, error: error.message });
  } finally {
    runningGame = 0;
  }
}

onmessage = ({ data }) => {
  if (data.cancel) {
    cancelledGame = Math.max(cancelledGame, data.cancel);
    if (runningGame && runningGame <= cancelledGame) engine.cancel();
  } else {
    queue = queue.then(() => handle(data));
  }
};
