import { createBoard } from "./board.js";
import { BLACK, Game, WHITE } from "./game.js";
import { KataGoOpponent } from "./katago.js";
import { Session } from "./session.js";
import { Memory } from "./storage.js";
import { PRESETS, RANKS, SEARCH_LIMITS, STYLES, YEARS, matchingPreset, strengthOf } from "./strength.js";

const $ = (id) => document.getElementById(id);
const memory = new Memory(localStorage);

let menu = memory.loadMenu();
let session = null;
let showPosition;

// Setup menu

const SLIDERS = {
  visits: ({ visits }) => String(visits),
  randomness: ({ randomness }) => `${randomness}%`,
  timeLimit: ({ timeLimit }) => `${timeLimit.toFixed(1)}s`,
};

function select(changes) {
  menu = { ...menu, ...changes };
  memory.saveMenu(menu);
  renderMenu();
}

function setUpMenu() {
  const addOptions = (id, options) =>
    $(id).append(...options.map(([value, text]) => new Option(text, value)));
  addOptions("style", Object.entries(STYLES));
  addOptions("humanRank", RANKS.map((rank) => [rank, rank]));
  addOptions("preAZRank", RANKS.map((rank) => [rank, rank]));
  addOptions("proYear", YEARS.map((year) => [year, year]));
  for (const id of ["style", "humanRank", "preAZRank"]) {
    $(id).onchange = ({ target }) => select({ [id]: target.value });
  }
  $("proYear").onchange = ({ target }) => select({ proYear: Number(target.value) });

  for (const button of document.querySelectorAll("[data-two-players]")) {
    button.onclick = () => select({ twoPlayers: button.dataset.twoPlayers === "true" });
  }
  for (const button of document.querySelectorAll("[data-board-size]")) {
    button.onclick = () => select({ boardSize: Number(button.dataset.boardSize) });
  }
  for (const button of document.querySelectorAll("[data-preset]")) {
    button.onclick = () => select({ search: PRESETS[button.dataset.preset] });
  }
  for (const id of Object.keys(SLIDERS)) {
    Object.assign($(id), SEARCH_LIMITS[id]);
    $(id).oninput = ({ target }) => select({ search: { ...menu.search, [id]: target.valueAsNumber } });
  }
  $("setup").onsubmit = (event) => {
    event.preventDefault();
    start();
  };
}

function renderMenu() {
  const press = (attribute, value) => {
    for (const button of document.querySelectorAll(`[${attribute}]`)) {
      button.ariaPressed = String(button.getAttribute(attribute) === String(value));
    }
  };
  press("data-two-players", menu.twoPlayers);
  press("data-board-size", menu.boardSize);
  press("data-preset", matchingPreset(menu.search));

  $("strength").hidden = menu.twoPlayers;
  for (const element of document.querySelectorAll("[data-style]")) {
    element.hidden = element.dataset.style !== menu.style;
  }
  for (const id of ["style", "humanRank", "preAZRank", "proYear"]) $(id).value = menu[id];
  for (const [id, text] of Object.entries(SLIDERS)) {
    const { min, max } = SEARCH_LIMITS[id];
    $(id).value = menu.search[id];
    $(id).style.setProperty("--filled", (menu.search[id] - min) / (max - min));
    $(id).ariaValueText = text(menu.search);
    $(`${id}-value`).textContent = text(menu.search);
  }
}

// Game

function start() {
  // The menu is out of reach during a game, so its saved state is also the game's setup.
  memory.saveMenu(menu);
  const game = new Game(menu.boardSize);
  memory.saveGame(game);
  open(game);
}

function open(game) {
  showPosition = createBoard($("board"), game.size, (point) => session.play(point));
  session = new Session({
    game,
    opponent: menu.twoPlayers ? null : new KataGoOpponent(strengthOf(menu)),
    onGameChange: (changed) => memory.saveGame(changed),
    onUpdate: render,
  });
  render();
}

function leave() {
  session.cancel();
  session = null;
  memory.clearGame();
  render();
}

function setUpGame() {
  $("new-game").onclick = leave;
  $("back").onclick = () => session.stepBack();
  $("forward").onclick = () => session.stepForward();
  $("return").onclick = () => session.returnToLatest();
  for (const button of document.querySelectorAll(".pass")) button.onclick = () => session.pass();
}

function render() {
  $("setup").hidden = session !== null;
  $("game").hidden = session === null;
  if (!session) {
    renderMenu();
    return;
  }

  const { game, isTwoPlayers, isViewingHistory, displayed } = session;
  const live = !isViewingHistory && !game.isOver;
  $("game").classList.toggle("two-players", isTwoPlayers);
  $("game").classList.toggle("history", isViewingHistory);
  $("opponent").textContent = session.opponentLabel;
  showPosition(displayed, session.canHumanMove);
  $("board").inert = isViewingHistory;
  $("return").hidden = !isViewingHistory;
  $("back").disabled = !session.canStepBack;
  $("forward").disabled = !session.canStepForward;

  $("status").textContent = session.status;
  $("turn").className = `dot ${game.toPlay === BLACK ? "black" : "white"}`;
  $("turn").hidden = !live || session.failed;
  $("pass").disabled = !session.canHumanMove;

  for (const [name, color] of Object.entries({ black: BLACK, white: WHITE })) {
    const captures = displayed.captures[color];
    $(`${name}-captures`).textContent = captures;
    $(`${name}-panel-captures`).textContent = `Captures ${captures}`;
    $(`${name}-status`).textContent = session.statusFor(color);
    $(`${name}-pass`).disabled = !session.canPass(color);
    $(`${name}-panel`).classList.toggle("waiting", live && game.toPlay !== color);
  }
}

setUpMenu();
setUpGame();
const savedGame = memory.loadGame(menu.boardSize);
if (savedGame) open(savedGame);
else render();
