// Facts shown on the page. Refresh before the switch-over.

// The Hero shows it followed by "+": a floor, the cargo test count rounded
// down to a multiple of 50 (461 tests on dev/trunk at 42372fc). Raise it when
// the Monday report (scripts/update/report.sh) says the test markers grew by half.
export const testsOnTrunk = 450;

export const links = {
  repository: "https://github.com/TermOxide/TermOxide",
  trunk: "https://github.com/TermOxide/TermOxide/tree/dev/trunk",
  license: "https://github.com/TermOxide/TermOxide/blob/dev/trunk/LICENSE",
  issues: "https://github.com/TermOxide/TermOxide/issues",
  discord: "https://discord.gg/zASww5YfSG",
  docs: "https://docs.termoxide.dev",
  // The main loop that redraws on a signal change (merged 2026-09-09).
  mainLoop: "https://github.com/TermOxide/TermOxide/pull/173",
  // The Event enum, whose code the Keyboard and mouse section shows.
  eventSource: "https://github.com/TermOxide/TermOxide/blob/dev/trunk/crates/termoxide_event/src/event.rs",
  // The external_app_rsx demo, whose rsx! code the Write this section shows.
  rsxDemo: "https://github.com/TermOxide/TermOxide/pull/206",
};

// A link that leaves the page opens in a new tab. Screen readers hear so from
// the hidden "new-tab" note in Base.astro.
export const linkAttributes = (href: string) =>
  href.startsWith("http") ? { target: "_blank", rel: "noopener", "aria-describedby": "new-tab" } : {};

// Main navigation. A Blog link goes after Docs, before GitHub, once it exists.
export const nav = [
  { label: "Status", href: "/#status" },
  { label: "Docs", href: links.docs },
  { label: "GitHub", href: links.repository },
  { label: "Discord", href: links.discord },
];
