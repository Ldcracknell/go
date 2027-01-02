import { Game, PASS, RESIGN } from "./game.js";
import { DEFAULT_MENU, RANKS, SEARCH_LIMITS, STYLES, YEARS } from "./strength.js";

const MENU = "go.menu";
const MOVES = "go.moves";

/** Remembers the menu, and the game in progress, in a Web Storage object such as localStorage. */
export class Memory {
  #storage;

  constructor(storage) {
    this.#storage = storage;
  }

  saveMenu(menu) {
    this.#storage.setItem(MENU, JSON.stringify(menu));
  }

  /** The saved menu, with the default for anything missing or out of range. */
  loadMenu() {
    let saved;
    try {
      saved = JSON.parse(this.#storage.getItem(MENU)) ?? {};
    } catch {
      saved = {};
    }
    const pick = (key, allowed) => (allowed.includes(saved[key]) ? saved[key] : DEFAULT_MENU[key]);
    const searchIsValid = Object.entries(SEARCH_LIMITS).every(([key, { min, max, step }]) => {
      const value = saved.search?.[key];
      return typeof value === "number" && value >= min && value <= max && Number.isInteger(value / step);
    });
    const search = searchIsValid
      ? {
          visits: saved.search.visits,
          randomness: saved.search.randomness,
          timeLimit: saved.search.timeLimit,
        }
      : { ...DEFAULT_MENU.search };
    return {
      twoPlayers: pick("twoPlayers", [true, false]),
      style: pick("style", Object.keys(STYLES)),
      humanRank: pick("humanRank", RANKS),
      preAZRank: pick("preAZRank", RANKS),
      proYear: pick("proYear", YEARS),
      search,
      boardSize: pick("boardSize", [9, 19]),
    };
  }

  /**
   * Only the moves are stored, as in the mobile apps, and replaying them rebuilds everything else.
   * The board size and opponent are in the menu, which can't change during a game.
   */
  saveGame(game) {
    const moves = game.moves.map((move) =>
      move === PASS ? PASS : `${move % game.size},${Math.floor(move / game.size)}`,
    );
    if (game.resigned) moves.push(RESIGN);
    this.#storage.setItem(MOVES, moves.join(" "));
  }

  clearGame() {
    this.#storage.removeItem(MOVES);
  }

  /** The saved game, or null if there is none or it does not replay as a legal game. */
  loadGame(size) {
    const moves = this.#storage.getItem(MOVES);
    if (moves === null) return null;
    const game = replay(size, moves);
    if (!game) this.clearGame();
    return game;
  }
}

function replay(size, moves) {
  const game = new Game(size);
  for (const move of moves.split(" ").filter(Boolean)) {
    if (game.isOver) return null;
    if (move === PASS) {
      game.pass();
    } else if (move === RESIGN) {
      game.resign();
    } else {
      const [, x, y] = move.match(/^(\d+),(\d+)$/) ?? [];
      if (!(x < size && y < size) || !game.play(Number(y) * size + Number(x))) return null;
    }
  }
  return game;
}
