---
name: ui-sdk-upstream-review
description: Summarize new commits or releases from Vercel UI SDK for the UI SDK Dart port. Use when reviewing upstream changes, assessing Jaspr and Flutter parity, or planning which upstream behavior to incorporate.
---

# Review upstream UI SDK changes

Use the UI SDK Dart checkout, whose remote is `Code-Growers/ui_sdk_dart`. Read the full pinned upstream commit from `UPSTREAM.md` and the implementation status in `COVERAGE.md`. The port implements shared Dart behavior in `packages/ui_sdk_core` with adapters in `packages/ui_sdk_jaspr` and `packages/ui_sdk_flutter`.

## Establish the range

Resolve the requested tag or commit from `https://github.com/vercel-labs/ui.git`. With no requested ref, take a fresh snapshot of upstream's default branch. Record the full baseline and target commits and the target commit date. Distinguish default-branch changes from published releases.

For a fresh read-only comparison, run from the Dart checkout.

```sh
baseline=$(sed -nE 's/^Generated .* at `([0-9a-f]{40})`.*/\1/p' UPSTREAM.md)
scratch=$(mktemp -d)
upstream="$scratch/upstream"
git clone --filter=blob:none --no-checkout https://github.com/vercel-labs/ui.git "$upstream"
target=$(git -C "$upstream" rev-parse 'refs/remotes/origin/HEAD^{commit}')
git -C "$upstream" merge-base --is-ancestor "$baseline" "$target"
git -C "$upstream" log --reverse --format='%h %s' "$baseline..$target"
git -C "$upstream" diff --name-status "$baseline" "$target"
```

Check the clone and ancestry results before interpreting the range. If the baseline equals the target, report that there are no new commits. If history diverged or the pin cannot be resolved, report that and label any merge-base comparison separately.

## Summarize and map changes

- Review the cumulative diff alongside commits, changesets, package changelogs, and tests. Group commits that ship one behavior. Confirm each claimed contract in source or tests.
- Prioritize public options, events, slots, disclosure and focus behavior, accessibility, agent discovery and actions, overlays, forms, and async state. Mention framework-specific or tooling work when it explains a Dart impact.
- For each material change, inspect the matching Dart controller, renderer and test. State whether the port already behaves that way, needs a change, or has a renderer-specific equivalent. Name the affected Dart packages and the smallest regression check that would prove the port.
- Lead with the priority order and any breaking contract. Link to immutable upstream commit or comparison URLs and the relevant Dart files. Identify findings that are inferred or still unverified.

When asked to incorporate changes, apply the selected behavior to the Dart packages and verify their normal entry points. Update coverage and generated schema or catalogue data as needed. Move the upstream pin only when the port has accounted for the whole revision range. A review by itself leaves code and the pin unchanged.
