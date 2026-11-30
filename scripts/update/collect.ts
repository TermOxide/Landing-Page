// Reads the facts the page states from the framework and crates.io, writes
// them to src/data/live.json, and copies the framework code the page shows
// into src/data/code/. Writes nothing unless every source answered. Run from
// the repository root:
//
//   node scripts/update/collect.ts
//
// Needs node 24 (it runs this file without a build step) and tar. GH_TOKEN or
// GITHUB_TOKEN, when set, raises the GitHub API rate limit; every source is
// public. What each field means: docs/page-upkeep.md, sections 4 and 5.
//
// Prints, for the code pull request, the framework commits the copies come
// from (docs/page-upkeep.md, section 7).
import { execFileSync } from "node:child_process";
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { links } from "../../src/data/facts.ts";

const repo = "TermOxide/TermOxide";
const livePath = "src/data/live.json";
const userAgent = "termoxide-landing-page (https://termoxide.dev)";
const token = process.env.GH_TOKEN || process.env.GITHUB_TOKEN;

// The rsx! demo is read from its pull request while it is open.
const rsxPull = Number(links.rsxDemo.split("/").pop());
const rsxPath = "demos/external_app_rsx/src/main.rs";

// Copies shown verbatim, and their source on dev/trunk.
const copies: Record<string, string> = {
  "external_app.rs": "demos/external_app/src/main.rs",
  "event.rs": "crates/termoxide_event/src/event.rs",
};

// "In review" rule (docs/page-upkeep.md, section 5).
const internalPrefixes = new Set(["ci", "adr", "docs", "demo", "chore", "format"]);
const internalLabel = "1.type: ci";
// Display names that the default rule (dashes to spaces, first letter upper
// case) gets wrong. Backticks show as code on the page.
const names: Record<string, string> = { rsx: "`rsx!`" };

interface Pull {
  number: number;
  title: string;
  labels: { name: string }[];
  base: { label: string };
  head: { label: string; sha: string };
  state: string;
}

interface FeatureInReview {
  name: string;
  // Open pull requests with this title prefix.
  count: number;
  // First pull request of the feature's stack, which the row links to.
  first: number;
}

async function get(url: string): Promise<Response> {
  const headers: Record<string, string> = { "User-Agent": userAgent };
  if (url.startsWith("https://api.github.com/")) {
    headers.Accept = "application/vnd.github+json";
    headers["X-GitHub-Api-Version"] = "2022-11-28";
    if (token) headers.Authorization = `Bearer ${token}`;
  }
  const response = await fetch(url, { headers });
  if (!response.ok && response.status !== 404) {
    throw new Error(`${url} answered ${response.status} ${response.statusText}`);
  }
  return response;
}

async function getJson<T>(url: string): Promise<T> {
  const response = await get(url);
  if (response.status === 404) throw new Error(`${url} answered 404 Not Found`);
  return (await response.json()) as T;
}

// Every open pull request, following the "next" links of the Link header.
async function openPulls(): Promise<Pull[]> {
  const pulls: Pull[] = [];
  let url: string | undefined = `https://api.github.com/repos/${repo}/pulls?state=open&per_page=100`;
  while (url) {
    const response = await get(url);
    if (response.status === 404) throw new Error(`${url} answered 404 Not Found`);
    pulls.push(...((await response.json()) as Pull[]));
    url = response.headers.get("link")?.match(/<([^>]+)>;\s*rel="next"/)?.[1];
  }
  return pulls;
}

// The text of a title before its first colon, or null without one.
const prefixOf = (title: string) => {
  const colon = title.indexOf(":");
  return colon > 0 ? title.slice(0, colon).trim().toLowerCase() : null;
};

const isInternal = (pull: Pull, prefix: string | null) =>
  prefix === null ||
  internalPrefixes.has(prefix) ||
  prefix.startsWith("ci/") ||
  pull.labels.some((label) => label.name === internalLabel);

const displayName = (prefix: string) =>
  names[prefix] ?? prefix.replaceAll("-", " ").replace(/^./, (first) => first.toUpperCase());

function inReview(pulls: Pull[]): FeatureInReview[] {
  const groups = new Map<string, Pull[]>();
  for (const pull of pulls) {
    const prefix = prefixOf(pull.title);
    if (isInternal(pull, prefix)) continue;
    groups.set(prefix!, [...(groups.get(prefix!) ?? []), pull]);
  }

  const features: FeatureInReview[] = [];
  for (const [prefix, group] of groups) {
    // Stacked on each other: one is based on the branch of another of the
    // same feature. Labels hold the owner, so a fork's branch never matches.
    const heads = new Set(group.map((pull) => pull.head.label));
    const bases = new Set(group.map((pull) => pull.base.label));
    // First of a stack: has a pull request of the feature on top of it, and
    // is not itself on top of one. With several stacks, the lowest number.
    const firsts = group
      .filter((pull) => bases.has(pull.head.label) && !heads.has(pull.base.label))
      .map((pull) => pull.number);
    if (firsts.length === 0) continue;
    features.push({ name: displayName(prefix), count: group.length, first: Math.min(...firsts) });
  }
  return features.sort((a, b) => a.first - b.first);
}

// Every Cargo.toml below a folder.
function cargoFiles(folder: string): string[] {
  const found: string[] = [];
  for (const entry of readdirSync(folder, { withFileTypes: true })) {
    const path = join(folder, entry.name);
    if (entry.isDirectory() && entry.name !== "target") found.push(...cargoFiles(path));
    else if (entry.name === "Cargo.toml") found.push(path);
  }
  return found;
}

// The version of each crate as written in the Cargo.toml files of dev/trunk
// ("0.9.2", not "0.9"). Fails when a crate is missing or the files disagree.
function versionsOn(trunk: string, crates: string[]): Record<string, string> {
  const texts = cargoFiles(trunk).map((path) => readFileSync(path, "utf8"));
  const versions: Record<string, string> = {};
  for (const crate of crates) {
    const line = new RegExp(`^\\s*${crate}\\s*=(.*)$`, "gm");
    const found = new Set<string>();
    for (const text of texts) {
      for (const [, value] of text.matchAll(line)) {
        const version = value.match(/"(\d[\d.]*)"/)?.[1];
        if (version) found.add(version);
      }
    }
    if (found.size === 0) throw new Error(`${crate} no longer appears in any Cargo.toml of dev/trunk.`);
    if (found.size > 1) throw new Error(`The Cargo.toml files of dev/trunk disagree on ${crate}: ${[...found].join(", ")}.`);
    versions[crate] = [...found][0];
  }
  return versions;
}

// The commit dev/trunk points at, read once so that every file comes from it.
async function trunkCommit(): Promise<string> {
  return (await getJson<{ sha: string }>(`https://api.github.com/repos/${repo}/commits/dev/trunk`)).sha;
}

async function downloadTrunk(folder: string, commit: string) {
  const response = await get(`https://codeload.github.com/${repo}/tar.gz/${commit}`);
  if (response.status === 404) throw new Error(`commit ${commit} of ${repo} answered 404 Not Found`);
  const archive = Buffer.from(await response.arrayBuffer());
  execFileSync("tar", ["xz", "-C", folder, "--strip-components=1"], { input: archive });
}

async function published(): Promise<string | null> {
  const response = await get("https://crates.io/api/v1/crates/termoxide");
  if (response.status === 404) return null;
  const { crate } = (await response.json()) as { crate: { max_stable_version: string | null; max_version: string } };
  return crate.max_stable_version ?? crate.max_version;
}

async function demosOnMain(): Promise<boolean> {
  const response = await get(`https://api.github.com/repos/${repo}/contents/demos?ref=main`);
  return response.status !== 404;
}

// The rsx! demo from its open pull request, or from dev/trunk once merged,
// with the commit it was read from (null: the dev/trunk commit).
async function rsxSource(trunk: string): Promise<{ text: string; commit: string | null }> {
  const pull = await getJson<Pull>(`https://api.github.com/repos/${repo}/pulls/${rsxPull}`);
  if (pull.state === "open") {
    const response = await get(`https://raw.githubusercontent.com/${repo}/${pull.head.sha}/${rsxPath}`);
    if (response.status === 404) throw new Error(`${rsxPath} is missing from PR #${rsxPull}.`);
    return { text: await response.text(), commit: pull.head.sha };
  }
  const onTrunk = join(trunk, rsxPath);
  if (!existsSync(onTrunk)) throw new Error(`PR #${rsxPull} is closed and ${rsxPath} is not on dev/trunk.`);
  return { text: readFileSync(onTrunk, "utf8"), commit: null };
}

async function main() {
  const trunk = mkdtempSync(join(tmpdir(), "termoxide-trunk-"));
  try {
    const commit = await trunkCommit();
    await downloadTrunk(trunk, commit);
    const previous = JSON.parse(readFileSync(livePath, "utf8"));

    const live = {
      published: await published(),
      rsxMerged: existsSync(join(trunk, rsxPath)),
      demosOnMain: await demosOnMain(),
      inReview: inReview(await openPulls()),
      versions: versionsOn(trunk, Object.keys(previous.versions)),
    };
    const rsx = await rsxSource(trunk);
    const code: Record<string, string> = { "external_app_rsx.rs": rsx.text };
    for (const [copy, source] of Object.entries(copies)) {
      const path = join(trunk, source);
      if (!existsSync(path)) throw new Error(`${source} no longer exists on dev/trunk.`);
      code[copy] = readFileSync(path, "utf8");
    }

    // Every source answered: write.
    writeFileSync(livePath, `${JSON.stringify(live, null, 2)}\n`);
    for (const [copy, text] of Object.entries(code)) writeFileSync(join("src/data/code", copy), text);

    const site = `https://github.com/${repo}`;
    console.log(`- Copied from dev/trunk at [\`${commit.slice(0, 7)}\`](${site}/commit/${commit}).`);
    if (rsx.commit) {
      console.log(
        `- \`external_app_rsx.rs\` from PR #${rsxPull} at [\`${rsx.commit.slice(0, 7)}\`](${site}/commit/${rsx.commit}).`,
      );
    }
  } finally {
    rmSync(trunk, { recursive: true, force: true });
  }
}

main().catch((error: Error) => {
  console.error(`Page facts not updated: ${error.message}`);
  process.exit(1);
});
