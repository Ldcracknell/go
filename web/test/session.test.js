import assert from "node:assert/strict";
import test from "node:test";
import { setImmediate as settle } from "node:timers/promises";
import { BLACK, Game, PASS, RESIGN, WHITE } from "../js/game.js";
import { Session } from "../js/session.js";

const at = (x, y) => y * 9 + x;
const twoPlayers = () => new Session({ game: new Game(9) });

class FakeOpponent {
  label = "12k";
  asked = 0;
  cancelled = 0;
  constructor(reply) {
    this.reply = reply;
  }
  async startGame() {}
  async chooseMove() {
    this.asked += 1;
    return this.reply();
  }
  cancel() {
    this.cancelled += 1;
  }
}

test("history is read-only and returns to live play", () => {
  const session = twoPlayers();
  assert.ok(!session.canStepBack && !session.canStepForward && session.canHumanMove);
  for (const [x, y] of [[1, 2], [2, 2], [2, 1], [3, 1], [2, 3], [3, 3], [8, 0], [4, 2], [3, 2]]) session.play(at(x, y));
  assert.equal(session.latestMoveIndex, 9);

  session.stepBack();
  assert.ok(session.isViewingHistory && session.canStepBack && session.canStepForward);
  assert.equal(session.status, "Move 8 of 9");
  assert.equal(session.displayed.board.cells[at(2, 2)], WHITE);
  assert.equal(session.displayed.captures[BLACK], 0);
  session.play(at(0, 0));
  session.pass();
  assert.equal(session.game.moves.length, 9);

  for (let i = 0; i < 20; i++) session.stepBack();
  assert.equal(session.displayedMoveIndex, 0);
  for (let i = 0; i < 20; i++) session.stepForward();
  assert.ok(!session.isViewingHistory && session.canHumanMove);

  session.play(at(2, 2));
  assert.equal(session.game.moves.length, 9, "ko still applies");
  session.pass();
  session.play(at(0, 0));
  session.stepBack();
  assert.equal(session.status, "Move 10 of 11 · White passed");
  session.returnToLatest();
  assert.ok(session.canHumanMove);
});

test("each player passes only on their own turn", () => {
  const session = twoPlayers();
  assert.ok(session.canPass(BLACK) && !session.canPass(WHITE));
  session.play(at(4, 4));
  assert.ok(session.canPass(WHITE) && !session.canPass(BLACK));
  session.pass();
  assert.equal(session.statusFor(BLACK), "Black to play · White passed");
  assert.equal(session.statusFor(WHITE), "Black to play");
});

test("the AI replies as White", async () => {
  const saved = [];
  const session = new Session({
    game: new Game(9),
    opponent: new FakeOpponent(() => at(0, 0)),
    onGameChange: (game) => saved.push(game.moves.length),
  });
  session.play(at(4, 4));
  assert.equal(session.status, "12k to play");
  session.play(at(5, 5));
  assert.equal(session.game.moves.length, 1, "no moves while the AI thinks");
  await settle();
  assert.equal(session.game.board.cells[at(0, 0)], WHITE);
  assert.ok(session.canHumanMove);
  assert.deepEqual(saved, [1, 2]);
});

test("the AI can pass and resign, and an illegal move becomes a pass", async () => {
  const replyWith = async (move) => {
    const session = new Session({ game: new Game(9), opponent: new FakeOpponent(() => move) });
    session.play(at(4, 4));
    await settle();
    return session;
  };
  const passed = await replyWith(PASS);
  assert.equal(passed.status, "Black to play · White passed");
  passed.pass();
  assert.ok(passed.game.isOver);
  assert.equal((await replyWith(RESIGN)).status, "White resigned. Black wins.");
  assert.equal((await replyWith(at(4, 4))).game.lastMove, PASS);
});

test("a cancelled session ignores the AI", async () => {
  const opponent = new FakeOpponent(() => at(0, 0));
  const session = new Session({ game: new Game(9), opponent });
  session.play(at(4, 4));
  session.cancel();
  session.cancel();
  await settle();
  assert.equal(opponent.cancelled, 1);
  assert.equal(session.game.moves.length, 1);
});

test("an AI failure is shown instead of passing", async () => {
  const opponent = new FakeOpponent(() => {
    throw new Error("out of memory");
  });
  const session = new Session({ game: new Game(9), opponent });
  session.play(at(4, 4));
  await settle();
  assert.equal(session.status, "KataGo failed: out of memory");
  assert.equal(session.game.moves.length, 1);
  assert.ok(!session.canHumanMove && session.canStepBack);
});

test("a resumed game asks for the move the AI still owes", async () => {
  const game = new Game(9);
  game.play(at(4, 4));
  const opponent = new FakeOpponent(() => at(0, 0));
  const session = new Session({ game, opponent });
  assert.ok(!session.canHumanMove);
  await settle();
  assert.equal(opponent.asked, 1);
  assert.ok(session.canHumanMove);
});
