# Database and RPC conventions

## Migrations

`supabase/migrations/` contains numbered forward-only schema and function changes. The current verified level is **050**. `supabase/tests/` contains pgTAP contract and security tests.

Applied migrations are history. Do not rewrite or renumber them. If the contract is wrong, create the next migration, test it locally, verify remote alignment, and document the change.

## RPC contract

Frontend services pass the custom session token as `p_session_token` and call named functions through the Supabase client. Functions resolve the owner with the project session helper, validate ownership and input, perform one transaction, and return the authoritative data needed by the UI.

Security-sensitive functions follow these conventions:

- `language plpgsql security definer` only when required;
- fixed `search_path = 'public','extensions'`;
- explicit owner/session authorization;
- `revoke all ... from public, authenticated`;
- grant execute to `anon` for the custom-session frontend convention;
- no `auth.uid()` and no direct table access from Flutter.

Use the service-role connection only for controlled server-side administration or migration tooling. Never ship it to the browser; the frontend receives only the anon/publishable key.

## Safe local workflow

```powershell
supabase start
supabase db reset
supabase test db
supabase migration list
```

Before `supabase db push`, confirm local and remote histories match and that only the intended migration is pending. Never run a production reset. Do not repeat a migration because a wrapper timed out; inspect migration history first.
