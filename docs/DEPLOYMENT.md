# Deployment

Production is [www.zad-al-mahdara.online](https://www.zad-al-mahdara.online/). The apex domain redirects with HTTP 308 to the canonical `www` host.

## Safe release sequence

1. Format changed Dart files and run `flutter analyze`.
2. Run focused tests, then the full Flutter suite.
3. Run `supabase db reset` and `supabase test db` locally.
4. Build `flutter build web --release`.
5. Review exact diff and `git diff --check`.
6. Stage only intended files, commit, and push `main`.
7. Apply a pending migration before deploying frontend code that depends on it.
8. Run `supabase migration list` and confirm local/remote alignment.
9. Wait for the Vercel deployment to become Ready.
10. Smoke-test canonical HTTP 200 and apex HTTP 308 → canonical.

Never deploy an incompatible frontend before its database contract. Never repeat a migration because a command wrapper timed out; reconcile actual Git, migration, and deployment state first. Never reset production.
