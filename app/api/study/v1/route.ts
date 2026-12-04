import { NextResponse } from "next/server";
import { z } from "zod";
import { getDayContent, getInsideStoryContent, SabbathContentUnavailableError } from "@/lib/adventech";
import { generateStudyAid, StudyAidError, studyAidHtml } from "@/lib/groq-study";

export const dynamic = "force-dynamic";
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Methods": "GET, OPTIONS" };
const query = z.object({
  resource: z.enum(["summary", "inside-story"]),
  quarter: z.string().regex(/^\d{4}-0[1-4]$/),
  lesson: z.string().regex(/^0[1-9]$|^1[0-4]$/),
  day: z.string().regex(/^0[1-7]$/).optional(),
  language: z.enum(["rw", "en", "fr", "sw"]),
});
export function OPTIONS() { return new Response(null, { status: 204, headers: CORS }); }

export async function GET(request: Request) {
  const parsed = query.safeParse(Object.fromEntries(new URL(request.url).searchParams));
  if (!parsed.success || (parsed.data.resource === "summary" && !parsed.data.day)) {
    return NextResponse.json({ error: "INVALID_STUDY_SELECTION" }, { status: 400, headers: CORS });
  }
  const input = parsed.data;
  try {
    // The backend resolves only published content. No arbitrary prompts,
    // notebook text, account data or reading history are accepted by this API.
    if (input.resource === "inside-story") {
      const sourceLanguage = input.language === "rw" ? "en" : input.language;
      const original = await getInsideStoryContent(input.quarter, input.lesson, sourceLanguage);
      if (input.language !== "rw") return NextResponse.json({ ...original, language: input.language, aiAssisted: false }, { headers: CORS });
      const output = await generateStudyAid({ operation: "translation", language: "rw", ...original });
      return NextResponse.json({ title: "Amakuru y’ahandi", contentHtml: studyAidHtml(output), language: "rw", sourceLanguage, officialUrl: original.officialUrl, aiAssisted: true, model: output.model, generatedAt: output.generatedAt }, { headers: { ...CORS, "Cache-Control": "no-store" } });
    }
    const original = await getDayContent(input.day!, { quarterId: input.quarter, lessonId: input.lesson, language: input.language });
    const output = await generateStudyAid({ operation: "summary", language: input.language, title: original.title, contentHtml: original.contentHtml });
    return NextResponse.json({ title: output.title, contentHtml: studyAidHtml(output), language: input.language, aiAssisted: true, model: output.model, generatedAt: output.generatedAt }, { headers: { ...CORS, "Cache-Control": "no-store" } });
  } catch (error) {
    const code = error instanceof StudyAidError ? error.code : error instanceof SabbathContentUnavailableError ? "CONTENT_UNPUBLISHED" : "CONTENT_UNAVAILABLE";
    return NextResponse.json({ error: code }, { status: error instanceof StudyAidError ? error.status : 404, headers: { ...CORS, "Cache-Control": "no-store", ...(error instanceof StudyAidError && error.status === 429 ? { "Retry-After": "60" } : {}) } });
  }
}
