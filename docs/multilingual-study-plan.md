# Multilingual library and connected study

Implementation plan, 4 December 2026. Builds on the existing Flutter client, Next.js public APIs and file-backed publications. No database migration or publishing is required.

1. Add a one-use local password form for the backend Groq credential. Implement bounded, cached server-side lesson summaries and Inside Story translation. Use a current production Groq model, configurable with `GROQ_MODEL`; never include its key in Flutter. Kinyarwanda Inside Story must show translated text or a clear retry state, never an English fallback.
2. Apply the requested content rules: books match the selected language; hymns use English for English/French and Kinyarwanda for Kinyarwanda/Kiswahili. Preserve saved editions and existing preferences. Add persistent grid/list layout and original edition covers.
3. Stage the downloaded PDFs privately, map their actual editions to master publications, extract existing text with source page numbers, and record rights separately. Unresolved redistribution permissions block in-app distribution. Do not equate personal-use downloads with permission to publish. No original-page reading option; scanned pages need validated OCR before text reading.
4. Fix reference parsing and complete passage navigation; connect book/lesson selections to existing notebooks with source metadata. Add regression coverage for ranges, nonconsecutive verses and cross-chapter references.
5. Prepare central advertising eligibility and an emergency disable control. Live serving stays disabled. Actual content language, rights, placement, audience, consent and policy review all gate eligibility. Personal notebooks and mixed/unsupported content never request ads.
6. Run backend checks and Flutter analysis/tests, inspect Android release configuration and tracked secrets, and exercise an available device/emulator. Record unavailable checks and remaining rights/privacy/Google Play blockers. Keep changes in focused feature-branch commits and preserve unrelated working changes.

The latest user instruction overrides the attachment's original-page mode and optional additional Kinyarwanda collection prompts. Do not add either feature. AI study aids are labelled and do not replace published lesson text. Translation quality requires Kinyarwanda review before release.
