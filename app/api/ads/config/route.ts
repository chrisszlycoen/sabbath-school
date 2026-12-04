import { NextResponse } from "next/server";
export const dynamic = "force-dynamic";
export function GET() {
  return NextResponse.json({
    disabled: process.env.ADS_EMERGENCY_DISABLED !== "false",
    testEnabled: process.env.ADS_TEST_ENABLED === "true",
    productionEnabled: false,
  }, { headers: { "Cache-Control": "no-store", "Access-Control-Allow-Origin": "*" } });
}
