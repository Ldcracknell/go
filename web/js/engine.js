import { PASS, RESIGN } from "./game.js";

// Calls into native/katago_web.cpp, which runs in the worker and in the tests.

const MODELS = "/models";
const MAIN_MODEL = "kata1-b6c96-s175395328-d26788732.txt.gz";
const HUMAN_MODEL = "b18c384nbt-humanv0.bin.gz";
const THREADS = 2;

// KataGoMoveKind in KataGoBridge.h.
const KIND_PLAY = 0;
const KIND_PASS = 1;
const KIND_RESIGN = 2;

/** KataGo itself. Wait for each call to finish before the next, apart from `cancel`. */
export class Engine {
  #module;
  #readModel;
  #unpacked = new Set();
  #reply;

  /** `readModel(name)` resolves to the bytes of a bundled network. */
  static async create(createModule, readModel) {
    const engine = new Engine();
    engine.#readModel = readModel;
    engine.#module = await createModule({ onReply: (reply) => engine.#reply(reply) });
    engine.#module.FS.mkdir(MODELS);
    return engine;
  }

  /** Loads what the opponent needs and clears any state from an earlier game. */
  async startGame({ size, profile }) {
    await this.#loadModels(Boolean(profile));
    await this.#call(
      "web_start_game",
      ["string", "string", "number", "number", "boolean"],
      [`${MODELS}/${MAIN_MODEL}`, `${MODELS}/${HUMAN_MODEL}`, THREADS, size, Boolean(profile)],
    );
  }

  async chooseMove({ size, komi, toPlay, moves, profile, search }) {
    await this.#loadModels(Boolean(profile));
    // Colors alternate from Black, whose code is 1.
    const history = moves.flatMap((move, i) =>
      move === PASS ? [1 + (i % 2), 1, -1, -1] : [1 + (i % 2), 0, move % size, Math.floor(move / size)],
    );
    const reply = await this.#call(
      "web_choose_move",
      [
        "string",
        "string",
        "number",
        "number",
        "number",
        "number",
        "array",
        "number",
        "number",
        "number",
        "number",
        "string",
      ],
      [
        `${MODELS}/${MAIN_MODEL}`,
        `${MODELS}/${HUMAN_MODEL}`,
        THREADS,
        size,
        komi,
        toPlay,
        new Uint8Array(Int32Array.from(history).buffer),
        moves.length,
        search?.visits ?? 0,
        (search?.randomness ?? 0) / 100,
        search?.timeLimit ?? 0,
        profile ?? null,
      ],
    );
    switch (reply.kind) {
      case KIND_PLAY:
        return reply.y * size + reply.x;
      case KIND_PASS:
        return PASS;
      case KIND_RESIGN:
        return RESIGN;
      default:
        throw new Error(`Unexpected KataGo move kind ${reply.kind}.`);
    }
  }

  /** Makes a search in progress finish early. */
  cancel() {
    this.#module._web_cancel();
  }

  async #loadModels(needHuman) {
    await this.#loadModel(MAIN_MODEL);
    // The larger human model is only loaded once a human-style opponent needs it.
    if (needHuman) await this.#loadModel(HUMAN_MODEL);
  }

  async #loadModel(name) {
    if (this.#unpacked.has(name)) return;
    this.#module.FS.writeFile(`${MODELS}/${name}`, await this.#readModel(name), { canOwn: true });
    this.#unpacked.add(name);
  }

  #call(name, types, args) {
    return new Promise((resolve, reject) => {
      this.#reply = (reply) => (reply.error ? reject(new Error(reply.error)) : resolve(reply));
      this.#module.ccall(name, null, types, args);
    });
  }
}
