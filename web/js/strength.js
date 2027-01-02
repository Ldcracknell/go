// The opponents on the setup menu, and how each one maps to a KataGo configuration.

/** All 29 human ranks supported by KataGo's Human SL model (20k through 9d). */
export const RANKS = [
  ...Array.from({ length: 20 }, (_, i) => `${20 - i}k`),
  ...Array.from({ length: 9 }, (_, i) => `${i + 1}d`),
];

export const FIRST_YEAR = 1800;
export const LAST_YEAR = 2023;
export const YEARS = Array.from({ length: LAST_YEAR - FIRST_YEAR + 1 }, (_, i) => FIRST_YEAR + i);

export const STYLES = {
  humanRank: "Human rank",
  preAZRank: "Pre-AlphaZero rank",
  proYear: "Pro year",
  visitsAndRandomness: "Visits & randomness",
};

/** Quick-fill settings for Visits & randomness. Randomness is a percentage, time is in seconds. */
export const PRESETS = {
  "12k": { visits: 1, randomness: 100, timeLimit: 2 },
  "8k": { visits: 1, randomness: 70, timeLimit: 2 },
  "4k": { visits: 8, randomness: 45, timeLimit: 2 },
  "1d": { visits: 48, randomness: 10, timeLimit: 2 },
};

export const SEARCH_LIMITS = {
  visits: { min: 1, max: 200, step: 1 },
  randomness: { min: 0, max: 100, step: 5 },
  timeLimit: { min: 0.5, max: 10, step: 0.5 },
};

export const DEFAULT_MENU = {
  twoPlayers: false,
  style: "humanRank",
  humanRank: "12k",
  preAZRank: "12k",
  proYear: LAST_YEAR,
  search: PRESETS["12k"],
  boardSize: 9,
};

export function matchingPreset(search) {
  return Object.keys(PRESETS).find((name) =>
    Object.keys(SEARCH_LIMITS).every((key) => PRESETS[name][key] === search[key]),
  );
}

/**
 * The AI chosen on the menu: its label, and either the exact KataGo `humanSLProfile` it plays as or
 * the search settings it uses.
 */
export function strengthOf(menu) {
  switch (menu.style) {
    case "preAZRank":
      return { label: `pre-AZ ${menu.preAZRank}`, profile: `preaz_${menu.preAZRank}` };
    case "proYear":
      return { label: `Pro ${menu.proYear}`, profile: `proyear_${menu.proYear}` };
    case "visitsAndRandomness": {
      const { search } = menu;
      return { label: matchingPreset(search) ?? `${search.visits}v · ${search.randomness}%`, search };
    }
    default:
      return { label: menu.humanRank, profile: `rank_${menu.humanRank}` };
  }
}
