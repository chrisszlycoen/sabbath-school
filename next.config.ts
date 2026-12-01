import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Keep tracing inside this application. A parent workspace lockfile exists
  // above the project and must not become the inferred deployment root.
  outputFileTracingRoot: process.cwd(),
  experimental: { cpus: 2 },
  async headers() {
    return [{ source: "/sw.js", headers: [{ key: "Cache-Control", value: "no-cache" }] }];
  },
};

export default nextConfig;
