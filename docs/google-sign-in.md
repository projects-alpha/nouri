# Google sign-in

How Google sign-in is set up for Nouri, and how to test it. Issue #12.

- Supabase project: **nouri** (`ivrtkuiuygwsubjhmtfw`)
- iOS bundle ID: `com.nouri.app`
- Flow: the iOS app gets a Google **ID token** with the GoogleSignIn SDK and exchanges it with
  Supabase Auth using `signInWithIdToken(provider: .google)`. Supabase checks the token's signature
  against Google's public keys and checks its client ID against an allowed list. Google never needs to
  know about Supabase, except for the Web client's redirect URI used by browser sign-in.

Never commit client secrets. Client IDs go in the Supabase dashboard and in git-ignored files only.

---

## Part 1: Setup

### 1. Create the OAuth clients (Google Cloud Console)
APIs & Services → Credentials → **Create credentials → OAuth client ID**. Set up the consent screen
first if Google asks.

**iOS client**
- Application type: **iOS**
- Bundle ID: `com.nouri.app`
- App Store ID and Team ID: leave blank for now

**Web client**
- Application type: **Web application**
- Authorized JavaScript origins: **leave empty** (we have no website)
- Authorized redirect URIs: add both, exactly as written (no trailing slash):
  ```
  https://ivrtkuiuygwsubjhmtfw.supabase.co/auth/v1/callback
  http://127.0.0.1:54321/auth/v1/callback
  ```
  The first is the cloud project. The second is local Supabase (`supabase start`).

Keep the **Web client secret** private. It goes only in the Supabase dashboard and the local `.env` below.

### 2. Turn on Google in the cloud project (Supabase dashboard)
Authentication → Sign In / Providers → **Google**:

| Field | Value |
|---|---|
| Enable | On |
| Client IDs | `<web client id>,<ios client id>` (Web first, comma, no spaces) |
| Client Secret | The Web client's secret |
| Skip nonce checks | On (the iOS GoogleSignIn SDK needs it) |

### 3. Turn on Google for local Supabase (optional)
Only needed to test sign-in against `supabase start`.

1. In `backend/supabase/config.toml`, set `enabled = true` under `[auth.external.google]`.
   (`skip_nonce_check = true` is already set.)
2. Create `backend/supabase/.env` (git-ignored) with:
   ```
   SUPABASE_AUTH_GOOGLE_CLIENT_ID=<web client id>,<ios client id>
   SUPABASE_AUTH_GOOGLE_SECRET=<web client secret>
   ```
3. Restart: `supabase stop && supabase start` from `backend/`.

### 4. iOS app (owner: tranade)
- Put the **iOS client ID** in `frontend/Config/Secrets.xcconfig` (git-ignored) as `GOOGLE_CLIENT_ID`.
  `Info.plist` reads it as `GIDClientID`.
- Add the GoogleSignIn package and the URL scheme (the iOS client ID reversed:
  `com.googleusercontent.apps.<...>`), then call `supabase.auth.signInWithIdToken(...)` with Google's ID token.
- Share the iOS client ID privately (not in git or issue comments).

---

## Part 2: Testing

Test in layers. Only the last two need a real Google account.

### Layer 1: database (no Google needed)
Signing in with any provider creates a row in `auth.users`. A row in `public.users` appears only once the
sign-up trigger migration exists (planned for #9 or #12). Until then, `public.users` stays empty after sign-in;
that's expected.

When the trigger exists, check it locally without Google:
```bash
cd backend && supabase db reset
docker exec -i supabase_db_nouri psql -U postgres -c \
  "insert into auth.users (id, email) values (gen_random_uuid(), 'test@example.com');
   select id, email from public.users;"
```
You should see the new user in `public.users`.

### Layer 2: Supabase accepts Google (browser, no app)
Checks that the client IDs, secret and provider settings are right.

1. Open in a browser:
   - Cloud: `https://ivrtkuiuygwsubjhmtfw.supabase.co/auth/v1/authorize?provider=google`
   - Local: `http://127.0.0.1:54321/auth/v1/authorize?provider=google`
2. Pick your Google account.
3. You land on a `127.0.0.1:3000` / `localhost:3000` page that **fails to load. That's expected** (no website).
   The URL contains `access_token=...`, which means sign-in worked.
4. Check the user exists:
   - Cloud: dashboard → Authentication → Users
   - Local: Studio at `http://127.0.0.1:54323` → Authentication → Users

To sign in again as a fresh user, delete the user there first.

### Layer 3: the exact call the app makes (optional)
Proves that `signInWithIdToken` will work, without the iOS app.

1. Get a Google ID token issued for **your** Web client, for example from Google's OAuth 2.0 Playground with
   "Use your own OAuth credentials" turned on (add `https://developers.google.com/oauthplayground` as a redirect
   URI on the Web client while testing, and remove it after).
2. Exchange it:
   ```bash
   curl -X POST "https://ivrtkuiuygwsubjhmtfw.supabase.co/auth/v1/token?grant_type=id_token" \
     -H "apikey: <anon key>" -H "Content-Type: application/json" \
     -d '{"provider":"google","id_token":"<id token>"}'
   ```
3. A JSON response with `access_token` and `user` means it works.

### Layer 4: end to end in the app
Once the Google button is in the app (#12, iOS side):
1. Run the app in the iPhone Simulator (Debug uses local Supabase, Release uses the cloud).
2. Tap **Sign in with Google**, pick an account, and check you land signed in.
3. Quit and relaunch the app. You should still be signed in.
4. Sign out, and check you're back on the sign-in screen.
5. Start sign-in and cancel. The app should show no error and stay on the sign-in screen.

### Troubleshooting

| Symptom | Likely cause |
|---|---|
| Google shows `redirect_uri_mismatch` | The redirect URI on the Web client doesn't exactly match (check `https`, the project ref, no trailing slash) |
| Supabase says the provider isn't enabled | Google isn't turned on in the dashboard, or locally `enabled = true` is missing / Supabase wasn't restarted |
| Supabase rejects the token's audience | The client ID that issued the token isn't in Supabase's **Client IDs** list |
| Error mentioning a nonce | **Skip nonce checks** is off |
| Signed in, but `public.users` is empty | The sign-up trigger migration hasn't been added yet (see Layer 1) |

---

## Pushing changes

- **Code and docs:** work on `anviimishra/feature/issue-12-google-sign-in`, commit with `(#12)` in the message,
  push, and open a PR into `dev` with `Closes #12`. Open it after PR #27 (users table) merges.
- **Database changes** (like the sign-up trigger): create them with `supabase migration new <name>` and test with
  `supabase db reset`. Push to the cloud with `supabase db push --remote` **only after the PR is merged**,
  and never from a branch that still has the empty placeholder migrations from `dev` (see PR #26).
- **Provider settings** (client IDs, secret, toggles) aren't in git. Change them in the Supabase dashboard.
