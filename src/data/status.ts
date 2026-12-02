// Items of the Status section, from 03-art-direction-brief.md. Text between
// backticks shows as code. "In review" comes from src/data/live.json, written
// by scripts/update/collect.ts; move a feature that leaves it to "Works today"
// by hand. Planned items have no link: nothing exists yet to point to.
import live from "./live.json" with { type: "json" };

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

// One feature under review, as scripts/update/collect.ts writes it.
interface FeatureInReview {
  name: string;
  count: number;
  first: number;
}
const inReview = live.inReview as FeatureInReview[];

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
      { text: "Published on crates.io", href: "https://crates.io/crates/termoxide", where: "crates.io" },
    ],
  },
  {
    id: "review",
    tone: "review",
    title: "In review",
    // Each feature links to the first pull request of its stack.
    items: inReview.map(({ name, count, first }) => ({
      text: name,
      href: `${repository}/pull/${first}`,
      where: `${count} open PRs, from #${first}`,
    })),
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
      { text: "Documentation" },
    ],
  },
];
