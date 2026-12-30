# AGENTS.md

## Commands & verification
- Only scripts are `npm run dev`, `npm run build`, `npm run start` — no test, lint, or typecheck scripts and no CI config. Verify with `npm run build` (Next runs TS checks) or `npx tsc --noEmit`.
- Requires `.env.local` with the two `NEXT_PUBLIC_SUPABASE_*` vars from `.env.example` and a live Supabase project (no local Supabase CLI or mock). README covers the one-time dashboard setup: disable "Confirm email" while testing, and add `/login` to Redirect URLs when deployed.

## Supabase owns schema and storage
- `supabase/schema.sql` is for fresh projects only (`create type app_status` and `create table applications` are not idempotent). For an existing project, run the four `supabase/add-*.sql` files once in the Supabase SQL editor.
- RLS policies, `delete_my_account()`, and private storage buckets (`resumes`: PDF ≤2 MB; `resume-photos`: JPEG ≤512 KB) are defined in SQL, not application code. Schema/storage changes require SQL editor updates; storage object paths must begin with `{auth.uid()}/`.

## Wiring
- `middleware.ts` gates every route except `/login` and static/image assets. Server code uses `@supabase/ssr` with `next/headers` cookies (`lib/supabase/server.ts`), browser code uses `lib/supabase/client.ts`; server actions/routes still call `auth.getUser()` themselves.
- Authenticated UI lives in `app/(app)/`: `/` → `components/Tracker.tsx` with mutations in `app/actions.ts`; `/resume` → `components/ResumeBuilder.tsx` with mutations in `app/(app)/resume/actions.ts`. `@/*` maps to the repo root.

## Non-obvious constraints
- PostgREST caps reads at 1,000 rows/request. Use `lib/fetchAll.ts` (pages of 1,000, ordered with an `id` tiebreaker for stable boundaries) for full-table reads instead of a plain `.select()`. `importApplications` also pages existing keys by 1,000, rejects >1,000 rows per call, inserts in 500-row batches, and dedupes case-insensitively on `company|role`.
- Export columns in `app/api/export/route.ts` (`COLUMNS`) must stay aligned with `components/ImportSheet.tsx` (`EXACT` header aliases) so exports can be re-imported. CSV prefixes formula-leading text (`=+-@`) with `'`, which the importer strips.
- `next.config.mjs` externalizes `exceljs`, `@react-pdf/renderer`, `pdfkit` and includes `node_modules/pdfkit/**/*` in file tracing — needed for XLSX/PDF builds on Vercel.
- `lib/resumePdf.tsx` uses `@react-pdf/renderer` built-in Times fonts (no TeX or font files), so CV text is Latin-only.
- Photo pipeline: `lib/photoClient.ts` crops to a 480×480 JPEG ≤250 KB in the browser (strips EXIF and stays under Next's 1 MB server-action body limit); `lib/photo.ts` re-checks JPEG bytes/dimensions/≤400 KB on upload *and* before PDF embedding because users can write directly to Storage.
- `deleteAccount` in `app/actions.ts` must remove `resumes/{user_id}/cv.pdf` and `resume-photos/{user_id}/photo.jpg` before calling the `delete_my_account()` RPC (SQL can't delete Storage objects); it re-checks the password with a separate non-persistent Supabase client so session cookies don't change.
- `/api/export` sets `runtime = "nodejs"`; `/api/export`, `/api/resume`, and `/api/resume/photo` set `dynamic = "force-dynamic"`. Resume/photo routes redirect to 60-second signed URLs rather than public links.
