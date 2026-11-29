import { NextResponse } from "next/server";

export function GET() {
  return NextResponse.json({ status: "ok", service: "rca-sda", apiVersion: 1 }, { headers: { "Cache-Control": "no-store" } });
}
