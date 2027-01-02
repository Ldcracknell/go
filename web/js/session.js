import { BLACK, PASS, RESIGN, WHITE, colorName, opponentOf } from "./game.js";

/**
 * One game on screen: turn handling, the AI opponent, and read-only move history.
 *
 * Without an `opponent`, two players share the screen. Against one, the human plays Black.
 * A `game` already in progress carries on from where it was, including the AI's turn.
 * `onGameChange` runs after every move, and `onUpdate` whenever there is something new to show.
 *
 * An opponent has a `label` and the methods `startGame(size)` and `chooseMove(game)`, which return
 * promises, and `cancel()`.
 */
export class Session {
  #opponent;
  #onGameChange;
  #onUpdate;
  #thinking = false;
  #failure = null;
  #viewed = null;
  #cancelled = false;

  constructor({ game, opponent = null, onGameChange = () => {}, onUpdate = () => {} }) {
    this.game = game;
    this.#opponent = opponent;
    this.#onGameChange = onGameChange;
    this.#onUpdate = onUpdate;
    // A failure here comes up again, and is reported, when the AI has to move.
    opponent?.startGame(game.size).catch(() => {});
    this.#requestAIMove();
  }

  get isTwoPlayers() {
    return this.#opponent === null;
  }
  get opponentLabel() {
    return this.#opponent?.label ?? "";
  }
  get failed() {
    return this.#failure !== null;
  }

  get latestMoveIndex() {
    return this.game.snapshots.length - 1;
  }
  get displayedMoveIndex() {
    return this.#viewed ?? this.latestMoveIndex;
  }
  get isViewingHistory() {
    return this.displayedMoveIndex < this.latestMoveIndex;
  }
  get canStepBack() {
    return this.displayedMoveIndex > 0;
  }
  get canStepForward() {
    return this.isViewingHistory;
  }
  /** The position on screen: its board, last move and captures. */
  get displayed() {
    return this.game.snapshots[this.displayedMoveIndex];
  }

  get canHumanMove() {
    if (this.isViewingHistory || this.game.isOver || this.#thinking) return false;
    return this.isTwoPlayers || this.game.toPlay === BLACK;
  }
  canPass(color) {
    return this.canHumanMove && this.game.toPlay === color;
  }

  /** Status line for a game against the AI. */
  get status() {
    if (this.isViewingHistory) return this.#historyStatus();
    if (this.game.isOver) return this.game.resultText();
    if (this.failed) return `KataGo failed: ${this.#failure}`;
    if (!this.isTwoPlayers && this.game.toPlay === WHITE) return `${this.opponentLabel} to play`;
    return this.#turnStatus();
  }

  /** Status line for `color` in a two-player game. */
  statusFor(color) {
    if (this.isViewingHistory) return this.#historyStatus();
    if (this.game.isOver) return this.game.resultText();
    if (this.game.toPlay === color) return this.#turnStatus();
    return `${colorName(this.game.toPlay)} to play`;
  }

  #historyStatus() {
    const { lastMove, lastColor } = this.displayed;
    const move = `Move ${this.displayedMoveIndex} of ${this.latestMoveIndex}`;
    return lastMove === PASS ? `${move} · ${colorName(lastColor)} passed` : move;
  }

  #turnStatus() {
    const { toPlay, lastMove } = this.game;
    const turn = `${colorName(toPlay)} to play`;
    return lastMove === PASS ? `${turn} · ${colorName(opponentOf(toPlay))} passed` : turn;
  }

  stepBack() {
    if (!this.canStepBack) return;
    this.#viewed = this.displayedMoveIndex - 1;
    this.#onUpdate();
  }

  stepForward() {
    if (!this.canStepForward) return;
    const next = this.displayedMoveIndex + 1;
    this.#viewed = next < this.latestMoveIndex ? next : null;
    this.#onUpdate();
  }

  returnToLatest() {
    this.#viewed = null;
    this.#onUpdate();
  }

  play(point) {
    if (this.canHumanMove && this.game.play(point)) this.#finishTurn();
  }

  pass() {
    if (!this.canHumanMove) return;
    this.game.pass();
    this.#finishTurn();
  }

  /** Stops the AI for good. The session ignores any move it is still working on. */
  cancel() {
    if (this.#cancelled) return;
    this.#cancelled = true;
    this.#opponent?.cancel();
  }

  #finishTurn() {
    this.#viewed = null;
    this.#onGameChange(this.game);
    this.#requestAIMove();
    this.#onUpdate();
  }

  async #requestAIMove() {
    const { game } = this;
    if (this.isTwoPlayers || game.isOver || game.toPlay !== WHITE) return;
    this.#thinking = true;
    let move;
    try {
      move = await this.#opponent.chooseMove(game);
    } catch (error) {
      this.#failure = error.message;
    }
    if (this.#cancelled) return;
    this.#thinking = false;
    if (this.failed) {
      this.#onUpdate();
      return;
    }
    if (move === RESIGN) game.resign();
    else if (move === PASS || !game.play(move)) game.pass();
    this.#finishTurn();
  }
}
