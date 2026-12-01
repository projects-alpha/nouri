# Nouri backend (Supabase)

Cloud project: **nouri** (`ivrtkuiuygwsubjhmtfw`), Postgres 17.
Run every `supabase` command from this `backend/` folder.

## 1. Install tools
- **Docker Desktop**, running.
- **Supabase CLI**, either:
  - With Homebrew: `brew install supabase/tap/supabase`
  - Without Homebrew: download `supabase_darwin_arm64.tar.gz` (Apple silicon) from the
    [latest release](https://github.com/supabase/cli/releases/latest), then
    `tar -xzf supabase_darwin_arm64.tar.gz supabase && mv supabase ~/.local/bin/`
    (make sure `~/.local/bin` is on your `PATH`).
- **Deno** is only needed to lint or test Edge Functions outside Docker. You can skip it for now.

Check with `supabase --version`.

## 2. Link to the cloud project (once per clone)
You need to be a member of the project on supabase.com, and you need the database password
(ask the project owner; it's never committed).
```bash
cd backend
supabase login                                       # opens the browser
supabase link --project-ref ivrtkuiuygwsubjhmtfw     # asks for the database password
```
`link` writes to `supabase/.temp/`, which is git-ignored.

## 3. Run locally
```bash
supabase start      # local Postgres, Auth, API, Studio, Edge Runtime; prints URLs and keys
supabase status     # print the URLs and keys again later
supabase stop       # shut everything down (your local data is kept)
```
- API: `http://127.0.0.1:54321` · Studio: `http://127.0.0.1:54323` · Email inbox (Mailpit): `http://127.0.0.1:54324`
- `supabase db reset` rebuilds the local database from `migrations/` and `seed.sql`.
- `supabase test db` runs the pgTAP tests in `supabase/tests/`.

**If `supabase start` fails pulling `postgrest`** (for example `postgrest:v17.1 not found`): after linking,
the CLI pins the API version to the cloud's, and sometimes that Docker image hasn't been published.
Delete the pin and start again:
```bash
rm supabase/.temp/rest-version && supabase start
```

## 4. Database changes (migrations)
```bash
supabase migration new <short_name>        # creates supabase/migrations/<timestamp>_<short_name>.sql
# write the SQL, then test it locally:
supabase db reset
# when it's merged, push it to the cloud:
supabase db push --remote --dry-run        # check exactly what will be applied
supabase db push --remote
supabase migration list --remote           # local and cloud should match
```
- **Never edit a migration that has been pushed.** Add a new one instead.
- Turn on row-level security for every table in `public`.

## 5. Edge Functions and secrets
```bash
cp supabase/functions/.env.example supabase/functions/.env    # add ANTHROPIC_API_KEY (git-ignored)
supabase functions serve --env-file supabase/functions/.env   # local, at http://127.0.0.1:54321/functions/v1/<name>
supabase secrets set --env-file supabase/functions/.env       # copy the same values to the cloud project
supabase secrets list                                         # shows names only, never values
```

## 6. Connect the iOS app
The app reads `SUPABASE_URL` and `SUPABASE_ANON_KEY` from `frontend/Config/` (see `frontend/README.md`).
- **Local (Debug):** the URL is already `http://127.0.0.1:54321`. Use the `ANON_KEY` printed by `supabase start`.
- **Cloud (Release):** the URL and anon key are in Dashboard → Project Settings → API.
- The anon key goes in `frontend/Config/Secrets.xcconfig` (git-ignored). Share cloud keys privately, never in git.
- `127.0.0.1` only works in the iOS Simulator. A real iPhone needs your Mac's LAN IP instead.

## Layout
- `supabase/config.toml`: local stack settings (keep `[db] major_version` the same as the cloud's)
- `supabase/migrations/`: database schema, one timestamped file per change
- `supabase/seed.sql`: test data for local development only (never pushed to the cloud)
- `supabase/functions/ask/`: question → QueryPlan → query → answer
- `supabase/functions/_shared/catalog.ts`: metric whitelist (**keep in sync** with `frontend/.../MetricName.swift`)

## Sign in with Apple / Google
Disabled in `config.toml` until credentials exist. Set `enabled = true` and provide
`SUPABASE_AUTH_APPLE_SECRET`, `SUPABASE_AUTH_GOOGLE_CLIENT_ID`, `SUPABASE_AUTH_GOOGLE_SECRET` in `backend/supabase/.env`.
