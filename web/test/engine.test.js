import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { readFile } from "node:fs/promises";
import test from "node:test";
import { Engine } from "../js/engine.js";
import { Game } from "../js/game.js";
import { PRESETS } from "../js/strength.js";

// Runs the real engine with the bundled networks.

const built = new URL("../engine/katago.mjs", import.meta.url);

test("KataGo plays legal moves", { skip: !existsSync(built) && "run npm run build first" }, async (t) => {
  const { default: createModule } = await import(built);
  const engine = await Engine.create(createModule, (name) =>
    readFile(new URL(`../../GoBeginner/Resources/${name}`, import.meta.url)),
  );
  const strengths = {
    "12k": { search: PRESETS["12k"] },
    "1d": { search: PRESETS["1d"] },
    rank_20k: { profile: "rank_20k" },
    rank_9d: { profile: "rank_9d" },
    preaz_1d: { profile: "preaz_1d" },
    proyear_1850: { profile: "proyear_1850" },
  };
  for (const [size, points] of [[9, [40]], [19, [60, 300, 72]]]) {
    for (const [name, strength] of Object.entries(strengths)) {
      await t.test(`${name} on ${size}x${size}`, async () => {
        const game = new Game(size);
        for (const point of points) assert.ok(game.play(point));
        await engine.startGame({ size, ...strength });
        const move = await engine.chooseMove({ size, komi: 7.5, toPlay: game.toPlay, moves: game.moves, ...strength });
        assert.ok(game.play(move), `played ${move}`);
      });
    }
  }

  await t.test("cancelling ends a long search early", async () => {
    const strength = { search: { visits: 200, randomness: 0, timeLimit: 10 } };
    const position = { size: 19, komi: 7.5, toPlay: 2, moves: [60], ...strength };
    await engine.startGame(position);
    const started = performance.now();
    await engine.chooseMove(position);
    const full = performance.now() - started;

    await engine.startGame({ ...position, moves: [61] });
    const restarted = performance.now();
    const search = engine.chooseMove({ ...position, moves: [61] });
    setTimeout(() => engine.cancel(), 30);
    await search;
    const cancelled = performance.now() - restarted;
    assert.ok(cancelled < full / 2, `${cancelled.toFixed()} ms instead of ${full.toFixed()} ms`);
  });

  await t.test("errors are reported", async () => {
    const position = { size: 9, komi: 7.5, toPlay: 2, moves: [40], profile: "rank_99k" };
    await assert.rejects(engine.chooseMove(position));
  });
});
