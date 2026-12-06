# Security Policy

## Supported versions

Laguan is pre-1.0. Security fixes land on `main` and the latest release only.

## Reporting a vulnerability

Do not open a public issue. Use GitHub private vulnerability reporting on the repository (Security tab → Report a vulnerability). If that is unavailable, contact the maintainer through GitHub.

Include:

- Affected version or commit
- Steps to reproduce
- Impact (credential leak, data loss, arbitrary file access)
- Any suggested fix

You can expect an initial response within 72 hours.

## Scope

High priority:

- Server token or password disclosure
- Path traversal in downloads or cache
- Unsafe handling of Subsonic, Jellyfin, or Plex responses
- Intent or deep-link hijacking
- Arbitrary file read or write

Out of scope:

- Issues that require a rooted device or physical access
- Vulnerabilities in the user's own music server
- Missing features

## Privacy

Laguan has no telemetry and no backend. Diagnostic logs stay on the device unless the user explicitly exports and shares them. Never include tokens in a report.
