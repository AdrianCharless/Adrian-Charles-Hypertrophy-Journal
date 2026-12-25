# Hyper Trophy

A lift tracker built for daily gym use. No app store, no account required, no backend server.
Open it in Safari, add it to your home screen, and it behaves like a native app, including offline.

## Features

**Log**
- Pick a split (Lower Body, Upper Body, etc.) from a dropdown built from your own history, or add a new one
- Selecting a split shows every exercise you've ever logged under it, with the most recent weight and
  reps for each, even exercises you skipped last time but did the session before
- "Use these exercises" pre-loads that full list into today's session so you're filling in numbers,
  not re-typing exercise names
- Picking an exercise in the set-entry sheet shows your last 5 sessions for it, so you always know
  what you're trying to beat before you log today's sets

**History**
- Every past workout, grouped by day, with the split and full exercise/set breakdown
- **Edit** any past workout: change the date, split, exercises, sets or times, then tap Save changes
  (it updates the original entry in place, nothing is duplicated)
- Delete any workout individually
- **Rename a workout or split**: a collapsible card at the top of History. Fix a misspelling once and every past workout updates
  (renaming onto an existing name offers to merge their history)
- **Backup** section: export your full log to a JSON file, or import one back in (adds anything not
  already present, safe to import over existing data)

**Social** (optional, needs the one-time cloud setup in `docs/SUPABASE_SETUP.md`)
- Email and password accounts, with your workouts backed up automatically and synced across phones
- Add friends by username, post a workout card with a caption from History (Share button), like and comment
- Friends only: nobody outside your accepted friends can see a post, and nobody can see your full log

**Progress**
- Pick any exercise and see a top-set trend chart, best/last top set, and total sessions logged

## Tech

- `index.html` — the app itself: HTML, CSS, and JavaScript in one file, no framework, no build step
- `sw.js` — a service worker that caches the app shell so it keeps working with no signal after the
  first successful load; uses a network-first strategy so updates show up immediately when you're online
- `config.js` — the cloud address and public key (empty until you finish the Supabase setup; empty means fully offline)
- `supabase/schema.sql` — the database tables and privacy rules, and `supabase/rls_test.sql`, a self-check for those rules
- `docs/SUPABASE_SETUP.md` — step by step cloud setup
- `icon.png` — the home screen icon, shipped as a real file (not embedded) since iOS Safari is
  unreliable about generating home screen icons from inline data URIs
- Workouts are always saved in the browser's `localStorage` first. With cloud setup and an account, they are also
  copied to your private database automatically (offline-first: no signal just means the upload waits)

## Live

Hosted at **https://hypertrophygymlog.netlify.app/**

**Installing on iPhone**
1. Open that link in **Safari** (must be Safari, not an in-app browser or another browser)
2. Tap the Share icon → **Add to Home Screen** → **Add**
3. Launch it from the home screen icon from then on

## Sample data

The History tab shows a **Load sample data** button whenever the log is empty, loading a 14-session
example month so you can explore the app before logging anything of your own.

## Data & backups

Without an account, everything is local to the device it was logged on. Use **Export data** in the History tab's
Backup section, because clearing Safari's site data or a factory reset wipes local logs.

With an account (after cloud setup), backup is automatic: every save uploads in the background, a new phone
gets your history by signing in, and signing out never deletes anything on the device. Syncing is last-change-wins
per workout, so editing the same workout on two phones keeps the newer edit and never touches your other workouts.
