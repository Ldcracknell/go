import assert from "node:assert/strict";
import test from "node:test";
import { BLACK, EMPTY, Game, PASS, WHITE } from "../js/game.js";

// The same cases as the iOS and Android rules tests.

const at = (x, y, size = 9) => y * size + x;

function play(...moves) {
  const game = new Game(9);
  for (const [x, y] of moves) assert.ok(game.play(at(x, y)), `${x},${y} is legal`);
  return game;
}

const koGame = () => play([1, 2], [2, 2], [2, 1], [3, 1], [2, 3], [3, 3], [8, 0], [4, 2], [3, 2]);

test("captures a single stone", () => {
  const game = play([1, 0], [0, 0], [0, 1]);
  assert.equal(game.board.cells[at(0, 0)], EMPTY);
  assert.deepEqual([game.captures[BLACK], game.captures[WHITE]], [1, 0]);
});

test("captures a group around a corner", () => {
  const game = play([1, 0], [2, 0], [0, 1], [0, 2], [8, 8], [1, 1], [8, 7]);
  assert.ok(game.play(at(0, 0)), "legal although it starts with no liberties");
  assert.equal(game.captures[WHITE], 2);
  assert.deepEqual([at(0, 0), at(1, 0), at(0, 1)].map((p) => game.board.cells[p]), [WHITE, EMPTY, EMPTY]);
});

test("edges do not wrap around", () => {
  const game = play([8, 3], [0, 4], [4, 4]);
  assert.equal(game.board.liberties(at(8, 3)), 3);
  assert.equal(game.board.liberties(at(0, 4)), 3);
});

test("rejects suicide, occupied points and points off the board", () => {
  const game = play([1, 0], [8, 8], [0, 1]);
  assert.equal(game.illegalReason(at(0, 0)), "suicide");
  assert.equal(game.illegalReason(at(1, 0)), "occupied");
  for (const point of [-1, 81, 1.5, undefined]) assert.equal(game.illegalReason(point), "off-board");
  assert.equal(game.play(at(0, 0)), false);
  assert.equal(game.moves.length, 3);
});

test("rejects an immediate ko recapture, but allows it after an exchange", () => {
  const game = koGame();
  assert.equal(game.illegalReason(at(2, 2)), "ko");
  game.play(at(8, 8));
  game.play(at(8, 7));
  assert.ok(game.play(at(2, 2)));
});

test("rejects repeating an older position", () => {
  // Black sends two stones and White captures both, so the simple ko rule does not apply.
  const game = play([1, 0], [0, 1], [2, 1], [1, 1], [3, 0], [8, 8], [0, 0], [2, 0]);
  assert.equal(game.captures[WHITE], 2);
  assert.equal(game.illegalReason(at(1, 0)), "superko");
});

test("two passes in a row score the game", () => {
  const game = play([2, 2]);
  game.pass();
  assert.equal(game.isOver, false);
  game.pass();
  assert.ok(game.isOver);
  assert.equal(game.resultText(), "Black 81, White 7.5. Black wins by 73.5.");
  assert.equal(game.play(at(0, 0)), false);
  assert.equal(game.lastMove, PASS);
});

test("passes must be consecutive, and shared empty points score for nobody", () => {
  const game = play([2, 2]);
  game.pass();
  game.play(at(3, 3));
  game.play(at(6, 6));
  game.pass();
  assert.equal(game.isOver, false);
  game.pass();
  assert.equal(game.resultText(), "White 8.5, Black 2. White wins by 6.5.");
});

test("resignation names the winner", () => {
  const game = play([2, 2]);
  game.resign();
  assert.equal(game.resultText(), "White resigned. Black wins.");
});
