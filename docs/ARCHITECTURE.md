# Architecture

## Shape of the system

```mermaid
flowchart TD
  U[User on phone or browser] --> F[Flutter Web / PWA]
  F --> S[Custom session-token RPC layer]
  S --> P[Supabase PostgreSQL]
  P --> R[RLS + SECURITY DEFINER functions]
  F --> V[Vercel production hosting]
```

The application is a Flutter Web/PWA frontend backed by Supabase PostgreSQL and hosted in production on Vercel. Feature code is grouped under `lib/features`; routing lives in `lib/core/routing`; data services call named RPC functions.

## Data access and authentication

This application does not use Supabase Auth. Login and registration create a custom `session_token`; server-side functions resolve that token to the current profile. The frontend calls RPCs only. It must not use `client.from()` for application table reads, `auth.uid()`, or service-role credentials.

Database functions use `SECURITY DEFINER` only where needed, set a fixed `search_path` (`public`, `extensions`), validate ownership/session state, and expose controlled execute grants. RLS remains enabled and direct table grants remain revoked.

## Local and production paths

Docker Desktop runs the local Supabase stack. Numbered SQL migrations evolve the schema and RPC contracts. Vercel builds the Flutter web output from the pushed `main` branch. A frontend change that depends on a new RPC is released only after its migration is applied and aligned.

The design favors Arabic RTL, small screens, low bandwidth, authoritative server responses, and targeted reconciliation instead of broad reloads.
