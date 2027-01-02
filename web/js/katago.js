/** The page's connection to the engine worker, which keeps its networks loaded between games. */
class KataGo {
  #worker;
  #pending = new Map();
  #lastId = 0;
  #lastGame = 0;

  newGame() {
    return ++this.#lastGame;
  }

  request(game, method, options) {
    return new Promise((resolve, reject) => {
      if (!crossOriginIsolated) throw new Error("open the app through its own server (npm start).");
      this.#worker ??= this.#startWorker();
      const id = ++this.#lastId;
      this.#pending.set(id, { resolve, reject });
      this.#worker.postMessage({ id, game, method, options });
    });
  }

  cancel(game) {
    this.#worker?.postMessage({ cancel: game });
  }

  #startWorker() {
    const worker = new Worker(new URL("./katago-worker.js", import.meta.url), { type: "module" });
    worker.onmessage = ({ data: { id, result, error } }) => {
      const { resolve, reject } = this.#pending.get(id);
      this.#pending.delete(id);
      if (error === undefined) resolve(result);
      else reject(new Error(error));
    };
    // The worker could not start, most likely because the engine has not been built.
    worker.onerror = () => {
      worker.terminate();
      this.#worker = undefined;
      for (const { reject } of this.#pending.values()) reject(new Error("the engine did not load."));
      this.#pending.clear();
    };
    return worker;
  }
}

const katago = new KataGo();

/** Offline opponent powered by KataGo. `strength` comes from strengthOf() and lasts for one game. */
export class KataGoOpponent {
  #strength;
  #game = katago.newGame();

  constructor(strength) {
    this.#strength = strength;
  }

  get label() {
    return this.#strength.label;
  }

  startGame(size) {
    return katago.request(this.#game, "startGame", { size, ...this.#strength });
  }

  chooseMove({ size, komi, toPlay, moves }) {
    return katago.request(this.#game, "chooseMove", { size, komi, toPlay, moves, ...this.#strength });
  }

  cancel() {
    katago.cancel(this.#game);
  }
}
