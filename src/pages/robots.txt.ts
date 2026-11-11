import type { APIRoute } from "astro";

// Built from `site` in astro.config.mjs, so the domain is written in one place.
export const GET: APIRoute = ({ site }) => {
  const sitemapURL = new URL("sitemap-index.xml", site);
  return new Response(`User-agent: *\nAllow: /\n\nSitemap: ${sitemapURL.href}\n`);
};
