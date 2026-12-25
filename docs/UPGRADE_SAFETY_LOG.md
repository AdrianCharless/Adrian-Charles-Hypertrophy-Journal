# Upgrade safety: failures found and fixed

Goal: people with data on their phone from before accounts existed must lose nothing.
Test: `upgrade_safety.py` (57 checks, runs in a real browser against a stand-in Supabase server).
Final result: 57/57 on Hyper Trophy and 57/57 on Aleena's Lifts, and every older suite still passes.

## Real problems found, and the fix for each
| # | Failure | Fix |
|---|---------|-----|
| 1 | Very old workouts with no id got a new random id on every app load, so each reload made them look new and the cloud collected duplicates. | On start, if any saved workout lacks an id, the ids are saved once (nothing else is changed), so they stay stable. |
| 2 | If the sync bookkeeping values in storage were damaged or the wrong type (a string, array, null, number), uploads silently stopped. | All bookkeeping reads now accept only plain objects and treat anything else as empty. |
| 3 | After deleting an account and creating a new one on the same phone, the phone's workouts were never uploaded. | The delete flow now resets the bookkeeping properly, and the uploader also stamps and uploads any workout that is missing a stamp. |
| 4 | The offline cache install used all-or-nothing caching, so one missing file (for example config.js) would have stopped offline support for everyone. | Each file is cached on its own and a failure is ignored. |
| 5 | If the cloud project was ever reset, the phone believed everything was already backed up and never re-uploaded. | Every sign-in re-offers all workouts on the phone. The server ignores copies it already has. |
| 6 | (Earlier round) A failed sign-up cleared the form, and the sign-in form did not return after signing up. | The form keeps what was typed (never the password), and the mode resets. |

## Test mistakes (app was right) that were corrected
Draft expectation (the app normally refreshes the draft's date and set fields), a storage wipe that my own test re-seeded,
a race between the automatic first upload and the failure injection, a function returned by a browser evaluate call,
a reused variable name, and a leftover dialog list.

## Scenarios covered
Opening the new version over existing data (storage untouched, draft kept) | first sign-up with 60 workouts | wiping Safari data then
signing back in (restored identical, field for field) | old-format sets | workouts with no ids | second phone with different data
(merge both ways) | damaged storage keys | unreadable workouts key | phone storage full during sync | no room for the account-switch
backup | exact backup bytes on account switch | server down at start | config.js missing | every set type surviving a round trip |
one oversize workout not blocking others | upload interrupted halfway then resumed | cloud wiped | five sign out/in cycles |
delete account then new account | edit in progress during a sync | delete versus later edit | import after sign-in (twice) |
1500 workouts up and back down | offline cache install with a missing file.

## Known limits (not failures, but be aware)
- The privacy rules in `schema.sql` have not been run on a real Supabase project from here. Run `rls_test.sql` (setup guide step 3).
- Conflicts use each phone's clock. A phone with its clock set far into the future could win a conflict over a correct phone.
- If you edit the same workout on two phones while both are offline, the later edit wins and the earlier edit is replaced.
