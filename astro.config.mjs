// @ts-check
import { defineConfig, fontProviders } from "astro/config";

import sitemap from "@astrojs/sitemap";

// https://astro.build/config
export default defineConfig({
  site: "https://termoxide.dev",
  integrations: [sitemap()],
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
