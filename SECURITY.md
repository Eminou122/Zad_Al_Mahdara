# Security

## Reporting

Please report suspected vulnerabilities privately rather than publishing credentials, tokens, PINs, reset codes, or exploit details in an issue. For application questions and help, the public support contact is WhatsApp **+222 49 41 34 35**.

## Security model

Zad Al-Mahdara uses custom session-token authentication rather than Supabase Auth. Flutter accesses data through owner-authorized RPCs; it does not read tables directly. PostgreSQL RLS remains enabled, sensitive functions use a fixed `SECURITY DEFINER` search path, and execute grants are controlled.

Forgotten-PIN requests avoid account-existence disclosure. Reset requests are bound to the intended account, use one-time expiring codes, and revoke old sessions after a successful reset. PINs, reset codes, service-role keys, and raw session secrets must never be logged or committed.

This document describes project practices, not a certification or security guarantee. Please include reproduction steps and sanitized evidence in a private report.
