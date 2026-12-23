import { bindings, defineConfig } from "cf/config";
import * as entrypoint from "./src/index.js" with { type: "cf-worker" };

// Separate API v2 target: it does not overwrite zero-survivors-api.
export default defineConfig({
  worker: {
    name: "zero-survivors-api-v2",
    entrypoint,
    compatibilityDate: "2026-12-23",
    observability: {
      enabled: true,
      traces: { enabled: true, headSamplingRate: 0.1 }
    },
    env: {
      FIREBASE_API_KEY: bindings.text("AIzaSyAPAXPxasxRi1BElbCC-Scox-x6hyS5P0k"),
      SESSION_SIGNING_SECRET: bindings.secret(),
      DB: bindings.d1({
        name: "zero-survivors-db",
        id: "e79fe213-b58d-4190-b8f6-1b80074ddf6a"
      }),
      MATCH_ROOMS: bindings.durableObject({
        worker: "zero-survivors-api",
        exportName: "MatchRoom"
      })
    }
  }
});
