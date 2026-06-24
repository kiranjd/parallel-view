# Contributing

Parallel View is early-stage macOS window-management software. Keep changes small, testable, and focused.

## Development

```bash
swift build --product ParallelView
swift test
./script/build_and_run.sh --test-mode
```

## Guidelines

- Keep the core layout code deterministic and testable.
- Put app-specific behavior in the app layer, not in `ParallelViewCore`.
- Avoid hardcoded personal paths, team IDs, signing identities, or machine-specific assumptions.
- Prefer focused tests for layout changes.
- Do not modify third-party app bundles as part of normal behavior.
