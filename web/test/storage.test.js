import assert from "node:assert/strict";
import test from "node:test";
import { Game } from "../js/game.js";
import { Memory } from "../js/storage.js";
import { DEFAULT_MENU, PRESETS, RANKS, YEARS, strengthOf } from "../js/strength.js";

function fakeStorage(values = {}) {
  const map = new Map(Object.entries(values));
  return {
    getItem: (key) => map.get(key) ?? null,
    setItem: (key, value) => map.set(key, String(value)),
    removeItem: (key) => map.delete(key),
  };
}

test("strengths map to KataGo profiles and labels", () => {
  assert.equal(RANKS.length, 29);
  assert.deepEqual([RANKS[0], RANKS.at(-1)], ["20k", "9d"]);
  assert.equal(YEARS.length, 224);
  const strength = (changes) => strengthOf({ ...DEFAULT_MENU, ...changes });
  assert.deepEqual(strength({ humanRank: "3d" }), { label: "3d", profile: "rank_3d" });
  assert.deepEqual(strength({ style: "preAZRank" }), { label: "pre-AZ 12k", profile: "preaz_12k" });
  assert.deepEqual(strength({ style: "proYear", proYear: 1850 }), { label: "Pro 1850", profile: "proyear_1850" });
  assert.equal(strength({ style: "visitsAndRandomness", search: { ...PRESETS["1d"] } }).label, "1d");
  const search = { visits: 25, randomness: 35, timeLimit: 1.5 };
  assert.equal(strength({ style: "visitsAndRandomness", search }).label, "25v · 35%");
});

test("the menu round-trips", () => {
  const memory = new Memory(fakeStorage());
  assert.deepEqual(memory.loadMenu(), DEFAULT_MENU);
  const menu = {
    twoPlayers: true,
    style: "proYear",
    humanRank: "5k",
    preAZRank: "3d",
    proYear: 1850,
    search: { visits: 120, randomness: 25, timeLimit: 4.5 },
    boardSize: 19,
  };
  memory.saveMenu(menu);
  assert.deepEqual(memory.loadMenu(), menu);
});

test("a damaged menu falls back to the defaults", () => {
  for (const saved of [
    "",
    "{",
    "null",
    "3",
    '{"boardSize":13,"style":"x","search":{"visits":0}}',
    '{"search":{"visits":true,"randomness":null,"timeLimit":"2"}}',
    '{"search":{"visits":"10","randomness":"","timeLimit":"0.5"}}',
    '{"search":{"visits":[10],"randomness":[0],"timeLimit":[2]}}',
  ]) {
    assert.deepEqual(new Memory(fakeStorage({ "go.menu": saved })).loadMenu(), DEFAULT_MENU);
  }
});

test("games round-trip with captures, ko, passes and endings", () => {
  const memory = new Memory(fakeStorage());
  assert.equal(memory.loadGame(9), null);
  const reload = (game) => {
    memory.saveGame(game);
    const loaded = memory.loadGame(game.size);
    assert.deepEqual(loaded.snapshots, game.snapshots);
    assert.equal(loaded.resultText(), game.resultText());
    return loaded;
  };
  assert.equal(reload(new Game(19)).moves.length, 0);

  const game = new Game(9);
  for (const [x, y] of [[1, 2], [2, 2], [2, 1], [3, 1], [2, 3], [3, 3], [8, 0], [4, 2], [3, 2]]) game.play(y * 9 + x);
  const ko = reload(game);
  assert.equal(ko.illegalReason(2 * 9 + 2), "ko");

  game.pass();
  const passed = reload(game);
  passed.pass();
  assert.ok(reload(passed).isOver);

  const resigned = new Game(9);
  resigned.resign();
  assert.ok(reload(resigned).isOver);
  memory.clearGame();
  assert.equal(memory.loadGame(9), null);
});

test("a damaged game is dropped", () => {
  for (const moves of ["4,4 4,4", "9,0", "0,9", "4", "4,x", "1,2,3", "-1,2", "pass pass 1,1", "resign pass"]) {
    const storage = fakeStorage({ "go.moves": moves });
    assert.equal(new Memory(storage).loadGame(9), null, moves);
    assert.equal(storage.getItem("go.moves"), null, moves);
  }
});
