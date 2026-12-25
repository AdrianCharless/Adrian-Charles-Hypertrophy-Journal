# Cloud setup (Supabase), about 15 minutes, free

This turns on accounts, automatic backup, friends and the feed. Until you do it, the apps keep working exactly
as before, fully offline, and the Social tab and Share button stay hidden.

Both apps (Hyper Trophy and Aleena's Lifts) share ONE Supabase project, so friends can follow each other
across both.

## 1. Create the project
1. Go to supabase.com, sign in with GitHub, and click **New project**.
2. Name it anything (for example `hyper-trophy`), pick the region closest to you, set a database password
   (save it in a password manager, you will not need it day to day), and click Create.
3. Wait about two minutes until the dashboard finishes loading.

## 2. Sign-up settings
Go to **Authentication > Providers > Email** (the exact menu names move around a little between releases).
- Keep **Email** enabled.
- Turn **Confirm email** OFF if you want friends to get in instantly. If you leave it on, new people have to
  tap a link in their inbox first (the app explains this). Supabase's built-in email sender is limited to a few
  emails per hour, which is fine for friends but not for a big launch.
- Set the minimum password length to 8.

Go to **Authentication > URL Configuration** and set **Site URL** to `https://hypertrophygymlog.netlify.app`.
Add the Aleena's Lifts address under **Redirect URLs** too (this is where password reset links send people).

## 3. Create the tables and privacy rules
1. Open **SQL Editor > New query**.
2. Paste the whole of `supabase/schema.sql` and click **Run**. It should end with "Success".
3. New query again. Paste `supabase/rls_test.sql` and click **Run**. It creates four pretend people, tries to
   break the privacy rules as each of them (72 checks), and rolls everything back so nothing is left behind.
   You want to see **ALL PRIVACY TESTS PASSED**. If you see an error starting with `FAIL`, do not launch,
   send me the message. If you see a different kind of error, it is likely a problem with the test script
   itself on Supabase, so send me that too.

Honest caveat: these two SQL files were syntax checked and the app was tested against a stand-in server that
copies their rules, but they have not been run against a real Supabase project yet. Step 3 is how you verify
them on the real thing.

## 4. Connect the apps
1. **Project Settings > API**. Copy the **Project URL** and the **anon public** key.
2. Put them in `config.js` in BOTH repos:
   ```js
   window.HT_CONFIG = {
     supabaseUrl: "https://YOURPROJECT.supabase.co",
     supabaseAnonKey: "eyJ...the anon public key..."
   };
   ```
   The anon key is meant to be public (it is visible to anyone who opens the site). The privacy rules from
   step 3 are what protect data. NEVER paste the `service_role` key anywhere in the apps.
3. Commit and push. Netlify redeploys. The next time someone opens the app, the Social tab appears.

## 5. Try it
1. Open the app, tap **Social > Create an account**, and make one.
2. Open the app in a private window or another phone and make a second account.
3. Search for the first username, send a request, accept it on the other side.
4. In History tap **Share** on a workout, add a caption, and post. Check it shows up for the friend, with
   likes and comments.
5. Log a workout on one phone and confirm it appears on the other after signing in there.

## Good to know
- **Existing workouts are safe.** The first time someone signs in, the workouts already on that phone are
  uploaded and merged with anything in their account. Nothing on the phone is deleted by signing in or out.
- **Different account on the same phone.** The app warns first and keeps the previous account's workouts in a
  separate backup on the device instead of mixing the two.
- **Free tier.** As far as I know, free Supabase projects pause after about a week without activity and can
  be resumed from the dashboard with your data intact, so check Supabase's current limits. Frequent
  use by you and your friends should keep it awake.
- **What friends can see.** Only the posts you share (date, split, exercises, times, caption). Never your
  email, your history, or your other workouts.
- **Deleting an account** (Social > Me) removes the account, cloud backup, posts and friendships. The workouts
  on the phone stay.
