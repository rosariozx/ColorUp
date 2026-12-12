import type { D1Migration } from "@cloudflare/vitest-pool-workers/config";

declare module "cloudflare:test" {
  interface ProvidedEnv {
    DB: D1Database;
    ADMIN_TOKEN: string;
    OWNER_VIEW_SECRET: string;
    TEST_MIGRATIONS: D1Migration[];
  }
}
