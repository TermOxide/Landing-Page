// Facts shown on the page. Refresh before the switch-over.

export const testsOnTrunk = 278;

export const links = {
  repository: "https://github.com/TermOxide/TermOxide",
  trunk: "https://github.com/TermOxide/TermOxide/tree/dev/trunk",
  license: "https://github.com/TermOxide/TermOxide/blob/dev/trunk/LICENSE",
  discord: "https://discord.gg/zASww5YfSG",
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
