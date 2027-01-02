// Go rules: positional superko, no suicide, Chinese area scoring.
//
// A point is its index, y * size + x. A move is a point, PASS or RESIGN.

export const EMPTY = 0;
export const BLACK = 1;
export const WHITE = 2;

export const PASS = "pass";
export const RESIGN = "resign";

export const opponentOf = (color) => 3 - color;
export const colorName = (color) => (color === BLACK ? "Black" : "White");

/** An immutable position. `key` is the same for equal boards of one size. */
export class Board {
  constructor(size, cells = new Array(size * size).fill(EMPTY)) {
    this.size = size;
    this.cells = cells;
    this.key = cells.join("");
  }

  with(color, points) {
    const cells = this.cells.slice();
    for (const point of points) cells[point] = color;
    return new Board(this.size, cells);
  }

  count(color) {
    return this.cells.filter((cell) => cell === color).length;
  }

  neighbors(point) {
    const { size } = this;
    const x = point % size;
    const out = [];
    if (x > 0) out.push(point - 1);
    if (x < size - 1) out.push(point + 1);
    if (point >= size) out.push(point - size);
    if (point < size * (size - 1)) out.push(point + size);
    return out;
  }

  /** The connected points that share `start`'s color, and every other point touching them. */
  region(start) {
    const color = this.cells[start];
    const points = new Set([start]);
    const border = new Set();
    // A Set visits values added while it is being iterated, so this spreads through the region.
    for (const point of points) {
      for (const next of this.neighbors(point)) {
        (this.cells[next] === color ? points : border).add(next);
      }
    }
    return { points, border };
  }

  liberties(point) {
    return [...this.region(point).border].filter((next) => this.cells[next] === EMPTY).length;
  }

  /** The position after `color` plays at `point`, and the stones that captures. */
  place(point, color) {
    const placed = this.with(color, [point]);
    const captured = new Set();
    for (const next of placed.neighbors(point)) {
      if (placed.cells[next] !== opponentOf(color) || captured.has(next)) continue;
      if (placed.liberties(next) === 0) placed.region(next).points.forEach((stone) => captured.add(stone));
    }
    return { board: placed.with(EMPTY, captured), captured: [...captured] };
  }
}

/**
 * Chinese area scoring: stones on the board plus empty points surrounded by one color.
 * Dead stones still on the board count as alive, so capture them before both players pass.
 */
export function areaScore(board, komi) {
  const area = [0, board.count(BLACK), board.count(WHITE)];
  const visited = new Set();
  board.cells.forEach((cell, point) => {
    if (cell !== EMPTY || visited.has(point)) return;
    const { points, border } = board.region(point);
    points.forEach((empty) => visited.add(empty));
    const colors = new Set([...border].map((stone) => board.cells[stone]));
    if (colors.size === 1) area[[...colors][0]] += points.size;
  });
  return { black: area[BLACK], white: area[WHITE] + komi };
}

function scoreText({ black, white }) {
  const format = (value) => (Number.isInteger(value) ? String(value) : value.toFixed(1));
  if (black > white) {
    return `Black ${format(black)}, White ${format(white)}. Black wins by ${format(black - white)}.`;
  }
  if (white > black) {
    return `White ${format(white)}, Black ${format(black)}. White wins by ${format(white - black)}.`;
  }
  return `Black ${format(black)}, White ${format(white)}. Draw.`;
}

export class Game {
  #positions;
  #koPoint = null;

  constructor(size, komi = 7.5) {
    if (size !== 9 && size !== 19) throw new RangeError("Only 9x9 and 19x19 are supported.");
    const board = new Board(size);
    this.size = size;
    this.komi = komi;
    this.toPlay = BLACK;
    /** Every move from the empty board, excluding resignation. */
    this.moves = [];
    /** The position before the first move, then after each move. */
    this.snapshots = [{ board, lastMove: null, lastColor: null, captures: [0, 0, 0] }];
    this.score = null;
    this.resigned = false;
    this.#positions = new Set([board.key]);
  }

  get #latest() {
    return this.snapshots.at(-1);
  }
  get board() {
    return this.#latest.board;
  }
  get lastMove() {
    return this.#latest.lastMove;
  }
  /** Stones captured by each color, indexed by color. */
  get captures() {
    return this.#latest.captures;
  }
  get isOver() {
    return this.score !== null || this.resigned;
  }

  /** Why the player to move can't play at `point`, or null if they can. */
  illegalReason(point) {
    const { board } = this;
    if (this.isOver) return "over";
    if (!Number.isInteger(point) || point < 0 || point >= board.cells.length) return "off-board";
    if (board.cells[point] !== EMPTY) return "occupied";
    if (point === this.#koPoint) return "ko";
    const next = board.place(point, this.toPlay).board;
    if (next.liberties(point) === 0) return "suicide";
    if (this.#positions.has(next.key)) return "superko";
    return null;
  }

  /** Plays at `point` and returns whether that was legal. */
  play(point) {
    if (this.illegalReason(point) !== null) return false;
    const { board, captured } = this.board.place(point, this.toPlay);
    const isKo =
      captured.length === 1 && board.region(point).points.size === 1 && board.liberties(point) === 1;
    this.#koPoint = isKo ? captured[0] : null;
    this.#positions.add(board.key);
    this.#record(board, point, captured.length);
    return true;
  }

  pass() {
    if (this.isOver) return;
    const ends = this.lastMove === PASS;
    this.#koPoint = null;
    this.#record(this.board, PASS, 0);
    if (ends) this.score = areaScore(this.board, this.komi);
  }

  resign() {
    if (!this.isOver) this.resigned = true;
  }

  resultText() {
    if (this.score) return scoreText(this.score);
    if (!this.resigned) return "";
    return `${colorName(this.toPlay)} resigned. ${colorName(opponentOf(this.toPlay))} wins.`;
  }

  #record(board, move, captured) {
    const color = this.toPlay;
    const captures = this.captures.slice();
    captures[color] += captured;
    this.moves.push(move);
    this.snapshots.push({ board, lastMove: move, lastColor: color, captures });
    this.toPlay = opponentOf(color);
  }
}
