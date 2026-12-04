import { NextResponse } from "next/server";

export function GET() {
  return NextResponse.json({ status: "ok", service: "rca-sda", apiVersion: 1,
    version: process.env.APP_VERSION || "development",
    sourceRevision: process.env.APP_SOURCE_REVISION || "unknown",
  }, { headers: { "Cache-Control": "no-store" } });
}
