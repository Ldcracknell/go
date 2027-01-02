import { BLACK, EMPTY, colorName } from "./game.js";

const STAR_LINES = { 9: [2, 4, 6], 19: [3, 9, 15] };
const ARROWS = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] };

/**
 * Draws a board inside `root` with one button per point. Arrow keys move between points.
 * Returns a function that shows a position.
 */
export function createBoard(root, size, onPlay) {
  root.style.setProperty("--size", size);
  root.replaceChildren(grid(size));

  const points = Array.from({ length: size * size }, (_, point) => {
    const button = document.createElement("button");
    button.type = "button";
    button.tabIndex = -1;
    button.dataset.point = `${point % size}-${Math.floor(point / size)}`;
    button.addEventListener("click", () => onPlay(point));
    return button;
  });
  root.append(...points);

  // Only one point is in the tab order, so Tab doesn't have to step through the whole board.
  let current = points[(points.length - 1) / 2];
  current.tabIndex = 0;
  for (const button of points) {
    button.addEventListener("focus", () => {
      current.tabIndex = -1;
      current = button;
      current.tabIndex = 0;
    });
  }
  root.onkeydown = (event) => {
    const step = ARROWS[event.key];
    if (!step) return;
    event.preventDefault();
    const point = points.indexOf(current);
    const x = (point % size) + step[0];
    const y = Math.floor(point / size) + step[1];
    if (x >= 0 && y >= 0 && x < size && y < size) points[y * size + x].focus();
  };

  return ({ board, lastMove }, enabled) => {
    root.classList.toggle("enabled", enabled);
    board.cells.forEach((cell, point) => {
      const button = points[point];
      const stone = cell === EMPTY ? "" : colorName(cell);
      button.className = cell === EMPTY ? "" : `stone ${cell === BLACK ? "black" : "white"}`;
      button.classList.toggle("last", point === lastMove);
      button.ariaLabel = `${point % size},${Math.floor(point / size)} ${stone || "empty"}`;
      button.ariaDisabled = String(!enabled || cell !== EMPTY);
    });
  };
}

function grid(size) {
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("viewBox", `0 0 ${size} ${size}`);
  svg.ariaHidden = "true";
  const end = size - 0.5;
  const lines = Array.from({ length: size }, (_, i) => `M0.5,${i + 0.5}H${end}M${i + 0.5},0.5V${end}`);
  const stars = STAR_LINES[size].flatMap((y) =>
    STAR_LINES[size].map((x) => `<circle cx="${x + 0.5}" cy="${y + 0.5}" r="${size === 9 ? 0.08 : 0.14}"/>`),
  );
  svg.innerHTML = `<path d="${lines.join("")}"/>${stars.join("")}`;
  return svg;
}
