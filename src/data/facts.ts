// Facts shown on the page. Refresh before the switch-over.

export const testsOnTrunk = 278;

export const links = {
  repository: "https://github.com/TermOxide/TermOxide",
  trunk: "https://github.com/TermOxide/TermOxide/tree/dev/trunk",
  license: "https://github.com/TermOxide/TermOxide/blob/dev/trunk/LICENSE",
  issues: "https://github.com/TermOxide/TermOxide/issues",
  discord: "https://discord.gg/zASww5YfSG",
  // The main loop that redraws on a signal change (merged 2026-09-09).
  mainLoop: "https://github.com/TermOxide/TermOxide/pull/173",
  // The Event enum, whose code the Keyboard and mouse section shows.
  eventSource: "https://github.com/TermOxide/TermOxide/blob/dev/trunk/crates/termoxide_event/src/event.rs",
  // The external_app_rsx demo, whose rsx! code the Write this section shows.
  rsxDemo: "https://github.com/TermOxide/TermOxide/pull/206",
};

// Main navigation. Docs and Blog go here, between Status and GitHub, once
// they exist (docs.termoxide.dev did not resolve on 2026-10-25).
export const nav = [
  { label: "Status", href: "#status" },
  { label: "GitHub", href: links.repository },
  { label: "Discord", href: links.discord },
];
