# Development on Windows

## Prerequisites

- Flutter/Dart compatible with `pubspec.yaml` (`sdk: ^3.11.5`).
- Docker Desktop with the Linux engine running for local Supabase.
- Git and PowerShell.

The repository's usual tool paths are:

```text
C:\Flutter\flutter\bin\flutter.bat
C:\Flutter\flutter\bin\dart.bat
```

## Install and run

```powershell
cd "C:\Users\Eminou Habiboullah\Projects\Zad_Al_Mahdara"
& "C:\Flutter\flutter\bin\flutter.bat" pub get
& "C:\Flutter\flutter\bin\flutter.bat" run -d chrome `
  --dart-define=SUPABASE_URL=YOUR_SUPABASE_URL `
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

Use placeholders or local secret injection only. Never commit `.env` files, service-role keys, PINs, reset codes, `build/web`, design references, or Supabase temporary state.

## Verification commands

```powershell
& "C:\Flutter\flutter\bin\flutter.bat" analyze
& "C:\Flutter\flutter\bin\flutter.bat" test
& "C:\Flutter\flutter\bin\flutter.bat" build web --release
```

For a focused change, run its directly related test file first, then the full suite.

## Local database

Start Docker Desktop's Linux engine, then:

```powershell
supabase start
supabase db reset
supabase test db
```

If Supabase reports that `dockerDesktopLinuxEngine` cannot be found, Docker Desktop is not ready. Start it, wait for the engine to become healthy, and rerun the command; do not alter migrations to work around a Docker startup problem.

## Git hygiene

Keep changes focused, inspect `git diff` and `git status`, and stage explicit paths only. Preserve the RPC-only frontend architecture and Arabic RTL behavior.
