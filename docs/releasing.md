# Publish a preview

When releasing all three packages together, set the same preview version and update the renderer dependencies to that Core version. A renderer-only fix can use a separate preview version and keep its existing hosted Core dependency. Each package has its own description, topics, licence, changelog and example. The package names must be available and the publisher must be signed in to pub.dev.

## Validate

Run analysis and tests with the checkout overrides and review the archive with the relevant dry-run command.

```sh
(cd packages/ui_sdk_core && dart pub publish --dry-run)
(cd packages/ui_sdk_jaspr && dart pub publish --dry-run)
(cd packages/ui_sdk_flutter && flutter pub publish --dry-run)
```

The renderer overrides point to the core checkout. They are excluded from the archives. The renderer pubspecs declare a hosted dependency on the core preview.

## Publish in dependency order

1. Publish `ui_sdk_core` with `dart pub publish` from its package directory.
2. Wait for `ui_sdk_core` at the new version to resolve from pub.dev. Verify both renderer packages in clean copies with the checkout overrides removed. Run dependency resolution, analysis, tests, and the publish dry run in those copies.
3. Publish `ui_sdk_jaspr` with `dart pub publish` and `ui_sdk_flutter` with `flutter pub publish` from the respective verified copies.
4. Install each renderer in a fresh consumer app from pub.dev and verify the bundled agent skill can be found. Follow the pub.dev publisher transfer process if the packages belong to a verified organization publisher.

The manually triggered Documentation workflow builds the Jaspr docs site in `site/` (it reads the guides in `docs/`), the Jaspr demo, and API references for GitHub Pages. The agent setup prompts live in `docs/agent-prompts/`; after editing one, run `dart run tool/sync_agent_prompts.dart` to copy it into the READMEs and guides. The workflow fails if a copy is out of date. The package metadata points to the guides in the GitHub repository. [Documentation site](https://code-growers.github.io/ui_sdk_dart/)

## Verify a stable candidate

Run the preview validation on the candidate commit. Record the OS, browser or Flutter build, device, and observed outcomes for the following checks.

- In Safari on a physical iPhone, use touch to open and dismiss a choice popup and confirmation. Confirm the background remains usable when the popup is nonmodal and that a modal keeps interaction inside until dismissal.
- In Safari with VoiceOver, move through Menu, Tree, and searchable Select. Check control and option names, announced expanded and selected states, focus after dismissal, and empty search announcements.
- On a physical Flutter target, use the platform screen reader and touch to complete the same demo flow. Check the focus return, announcement order, and app-defined confirmation.
- Compare the two renderers against the [documented interaction differences](renderer-differences.md) and check the [port coverage](../COVERAGE.md) for differences affecting the release.

Record simulator and desktop browser results separately from on-device results.
