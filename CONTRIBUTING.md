# Contributing to Laguan

Thanks for helping. Laguan is a GPL-3.0 music player for local libraries and personal music servers. Please keep changes small, tested, and free of tracking.

## Before you start

- Read [PRD.md](PRD.md) for scope. Features outside the PRD need an issue first.
- Check existing issues and the backlog in [docs/BACKLOG.md](docs/BACKLOG.md).
- For security problems, do not open a public issue. See [SECURITY.md](SECURITY.md).

## Setup

```sh
flutter create . --org com.github.zen2909 --project-name laguan --platforms=android,ios
flutter pub get
flutter test
```

If `flutter create` rewrites tracked files, restore them with `git checkout -- <file>` and run `flutter pub get` again.

## Workflow

1. Fork the repo and create a branch: `feat/local-scan`, `fix/lockscreen-art`, `docs/backlog`.
2. Make one focused change. Avoid unrelated refactors in the same PR.
3. Add or update tests. New non-trivial logic needs a test.
4. Run `dart format .`, `flutter analyze`, and `flutter test`.
5. Open a PR using the template. Link the issue it closes.

## Commit messages

Use Conventional Commits:

```text
feat(player): add sleep timer
fix(subsonic): handle expired session
docs(readme): document iOS import
```

## Code rules

- GPL-3.0-or-later. Do not copy code with an incompatible license.
- No analytics, crash reporting, or tracking SDKs. No Firebase or Play Services.
- No proprietary dependencies. Everything must be F-Droid compatible.
- User-visible strings go through localization; add both `id` and `en`.
- Respect accessibility: screen readers, dynamic type, 48 dp touch targets.
- Never log server tokens, passwords, or file paths with user names.
- Server adapters must respect permissions (for example, Plex `canDownload`).

## Translations

Translations will be managed in Weblate once the first build is out. Until then, edit the ARB files directly and keep keys stable.

## Review

A PR is ready when CI is green, the acceptance criteria in the linked issue pass, and there is no new telemetry or proprietary dependency.
