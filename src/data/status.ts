// Items of the Status section, from 03-art-direction-brief.md. Move an item
// when its pull requests are merged. Text between backticks shows as code.
// Planned items have no link: nothing exists yet to point to.

export interface StatusItem {
  text: string;
  href?: string;
  // Where the link goes, shown on the right of the row.
  where?: string;
}

export interface StatusGroup {
  id: string;
  tone: "works" | "review" | "planned";
  title: string;
  items: StatusItem[];
}

const repository = "https://github.com/TermOxide/TermOxide";

export const status: StatusGroup[] = [
  {
    id: "works",
    tone: "works",
    title: "Works today",
    items: [
      {
        text: "Signals, memos and effects, from Leptos `reactive_graph` 0.2",
        href: `${repository}/tree/dev/trunk/crates/termoxide_reactive`,
        where: "crates/termoxide_reactive",
      },
      { text: "Redraw on signal change; an idle app draws nothing", href: `${repository}/pull/173`, where: "#173" },
      { text: "Keyboard and mouse events", href: `${repository}/pull/191`, where: "#191" },
      { text: "Builder API: `el(Container)`, `text(..)`", href: `${repository}/tree/dev/trunk/demos`, where: "demos" },
      {
        text: "Drawn with ratatui on crossterm; ratatui writes only the cells that differ",
        href: `${repository}/tree/dev/trunk/crates/termoxide`,
        where: "crates/termoxide",
      },
      {
        text: "Hot reload: `termoxide run` rebuilds the app when its sources change and keeps its state",
        href: `${repository}/tree/dev/trunk/crates/termoxide_hot_reload`,
        where: "crates/termoxide_hot_reload",
      },
    ],
  },
  {
    id: "review",
    tone: "review",
    title: "In review",
    items: [
      { text: "`rsx!` macro", href: `${repository}/pull/204`, where: "PRs #202 to #206" },
      { text: "`Button` and `ProgressBar` components", href: `${repository}/pull/200`, where: "PRs #199 to #201" },    ],
  },
  {
    // dev/trunk has a taffy layout engine behind a feature flag, not wired to
    // the run loop; the team kept it under "Planned" (2026-10-31).
    id: "planned",
    tone: "planned",
    title: "Planned",
    items: [
      { text: "Flexbox layout with taffy" },
      { text: "Focus handling" },
      { text: "Widget library" },
      { text: "Published crate and documentation" },
    ],
  },
];
