## Summary

<!-- Explain the change and why it is needed. Link related issues with Fixes #123. -->

## Scope

- [ ] Godot client
- [ ] Gin server
- [ ] API contract
- [ ] Android or deployment configuration
- [ ] Documentation

## Changes

-

## Verification

<!-- List the commands and manual checks you performed. -->

```text
tools/client lint
tools/client test
tools/client integration
cd server && go test ./...
```

- [ ] I ran the relevant automated tests.
- [ ] I manually verified the affected user flow.
- [ ] I added or updated tests where behavior changed.

## API and data impact

- [ ] No API or persistent-data changes.
- [ ] API changes are backward compatible.
- [ ] API or data migration details are documented below.

<!-- Include endpoint, request/response, database, migration, and client compatibility details. -->

## Privacy and security

- [ ] No credentials, tokens, private messages, media, exports, or backups are included in this PR.
- [ ] No generated PNG/GLB assets or local Blender Python scripts are committed.
- [ ] The change preserves isolation between the two users of a private instance.
- [ ] I considered authentication, authorization, and sensitive-data handling where applicable.

## UI evidence

<!-- For visual Godot changes, add before/after screenshots or a short recording. -->

## Checklist

- [ ] GDScript is formatted (`tools/client format`) and linted (`tools/client lint`).
- [ ] Documentation and configuration examples are up to date.
- [ ] The change is focused and ready for review.
