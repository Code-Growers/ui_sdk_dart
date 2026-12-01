# Publish a preview

Set the same preview version for all three packages and update the renderer dependencies to that core version. Each package has its own description, topics, licence, changelog and example. The package names must be available and the publisher must be signed in to pub.dev.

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

The manually triggered Documentation workflow builds the guide site, Jaspr demo, and API references for GitHub Pages. The package metadata points to the guides in the GitHub repository. [Documentation site](https://code-growers.github.io/ui_sdk_dart/)
