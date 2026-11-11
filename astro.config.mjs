// @ts-check
import { defineConfig, fontProviders } from "astro/config";

import sitemap from "@astrojs/sitemap";

// https://astro.build/config
export default defineConfig({
  site: "https://termoxide.dev",
  integrations: [sitemap()],
  // The page has one small stylesheet: inside the HTML it no longer delays the
  // first paint with a request of its own.
  build: {
    inlineStylesheets: "always",
  },
  // Captures are terminal text: lossless WebP keeps every glyph sharp and is
  // about a third lighter than the PNG.
  image: {
    service: {
      entrypoint: "astro/assets/services/sharp",
      config: {
        webp: { lossless: true, effort: 6 },
      },
    },
  },
  // Downloaded at build time and served from the site itself, so visitors
  // never send a request to Google.
  fonts: [
    {
      name: "Fira Sans",
      cssVariable: "--font-sans",
      provider: fontProviders.google(),
      weights: [400, 500, 600],
      styles: ["normal"],
      fallbacks: ["sans-serif"],
    },
    // Google's named subsets leave out the right arrow (U+2192) used in the
    // Watch path and the pipeline, although Fira Sans draws it.
    {
      name: "Fira Sans",
      cssVariable: "--font-sans",
      provider: fontProviders.google(),
      weights: [400],
      styles: ["normal"],
      fallbacks: ["sans-serif"],
      options: {
        experimental: {
          glyphs: ["→"],
        },
      },
    },
    {
      name: "Fira Mono",
      cssVariable: "--font-mono",
      provider: fontProviders.google(),
      weights: [400, 500],
      styles: ["normal"],
      fallbacks: ["monospace"],
    },
  ],
});
