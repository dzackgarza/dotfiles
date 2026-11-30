import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    include: ["src/lib/__tests__/**/*.test.ts"],
    environment: "node",
    setupFiles: ["./test/runtime.ts"],
    sequence: { hooks: "stack" },
    hookTimeout: 60_000,
  },
});
