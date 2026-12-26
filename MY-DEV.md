# my-dev: Trio `dev` + my patches under test

`my-dev` is my personal build branch: [nightscout/Trio `dev`](https://github.com/nightscout/Trio/tree/dev), plus a set of patch files I apply right before building. I build and run it on my phone.

**The source on this branch is exactly `dev`.** The only things ever committed here are:

- the patch files in `patches/`,
- this tracker, and
- the scaffolding: `scripts/my-dev-patches.sh` and the `sync-my-dev` skill (`.claude/skills/sync-my-dev/`).

Never commit an applied patch, a changed submodule pin or a changed `.gitmodules`. `scripts/my-dev-patches.sh verify` checks this. Never open an upstream PR from this branch.

**Overview:** [ssabo/Trio#5](https://github.com/ssabo/Trio/pull/5) is a draft PR of `my-dev` against `dev`, labeled `do not merge`. It's only there to view the patches and scaffolding in one place.

**Last synced with `dev`:** 2026-12-22, nightscout/Trio `dev` at `e1732d8` (APP_DEV_VERSION 1.1.0.5)

## Building

On a clean checkout of `my-dev`:

```bash
git submodule sync --recursive && git submodule update --init --recursive
```

```bash
scripts/my-dev-patches.sh apply
```

Then build. To take the patches back out:

```bash
scripts/my-dev-patches.sh unapply
```

Xcode rewrites `.xcstrings` files when it builds, which stops a plain `unapply`. `unapply --force` restores every file the patches touch, discarding any other edits in them.

The GitHub Actions browser build applies `patches/*` by itself.

## Patches

One entry per change. A change that spans repos has one part, and one patch file, per repo. All of an entry's parts are applied together.

### `omnipod-approx-reservoir`

The home screen shows an estimated Omnipod reservoir level (`~145 U`) instead of `50+ U`.

| | OmnipodKit part | Trio part |
|---|---|---|
| **What it does** | Adds a pod fill amount setting and `OmniPumpManager.approximateReservoirLevel` | Shows that estimate on the home screen |
| **Patch file** | `patches/omnipod-approx-reservoir.OmnipodKit.patch` | `patches/omnipod-approx-reservoir.Trio.patch` |
| **Made against** | `trio-next-dev` @ `4aee9d3` (what `dev` pins) | `dev` @ `e1732d8` |
| **Upstream branch** | [`feat/approximate-reservoir-next-dev`](https://github.com/ssabo/omnipodkit/tree/feat/approximate-reservoir-next-dev) | [`feature/omnipod-approximate-reservoir`](https://github.com/ssabo/Trio/tree/feature/omnipod-approximate-reservoir) |
| **Upstream PR** | [loopandlearn/OmnipodKit#217](https://github.com/loopandlearn/OmnipodKit/pull/217) (base `next-dev`) | Not opened yet. Fork PR, for viewing only: [ssabo/Trio#3](https://github.com/ssabo/Trio/pull/3) |
| **Status** | Open, no conflicts as of 2026-12-22. The 2026-12-05 review is addressed and replied to; waiting for the reviewer | Waits on OmnipodKit#217 |
| **Matches upstream PR at** | `1724a0d` | n/a |
| **Customized for my build** | Yes. `trio-next-dev` still has the older `ReservoirLevel` type, so `reservoirText` and `spokenReservoirText` in `OmniSettingsViewModel.swift` differ from #217 | Yes. Leaves out the upstream branch's `.gitmodules` and OmnipodKit pin changes, since the OmnipodKit patch replaces them |
| **Depends on** | none | The OmnipodKit part |
| **Drop when** | #217 is merged and Trio `dev` pins a commit that includes it | The Trio PR is merged into `dev` |

Notes:

- The same OmnipodKit code has been through a real pod change on my phone.
- Squash the Trio commits before upstreaming; the first one adds an estimator that the second one removes.
- #217 replaces [#213](https://github.com/loopandlearn/OmnipodKit/pull/213) (closed).

### Retired

| Patch or branch | Why it was retired |
|---|---|
| ssabo/omnipodkit `feat/approximate-reservoir-trio-next-dev` (`2814223`) | The build-only copy of the OmnipodKit patch, from when `my-dev` pinned a fork. `patches/omnipod-approx-reservoir.OmnipodKit.patch` was exported from it and replaces it. |
| ssabo/Trio `claude/nifty-hamilton-fctxkb` (`watch-running-preset`) | Landed upstream: [nightscout/Trio#1796](https://github.com/nightscout/Trio/pull/1796) was merged into `dev` on 2026-11-30. `my-dev` now gets it from `dev`. |
| ssabo/omnipodkit `feat/approximate-reservoir` (`a144627`) | The OmnipodKit patch written against `dev`, then merged with `next-dev`. It's replaced by `feat/approximate-reservoir-next-dev`, which has the same feature code. Its upstream PR, #213, is closed. |

## Why patch files

Trio `dev` pins its own branch of some kits. OmnipodKit is pinned on `trio-next-dev`, while the upstream PR targets `next-dev`, and the two have diverged. A patch file lets my build carry a version adapted to what `dev` pins, without a second fork branch or a changed submodule pin.

**The upstream PR branch is the source of truth.** Make changes there first, then bring them into the patch file. Only edit the patch directly to adapt it to what `dev` pins, and say so in its "Customized" row.

## Patch files

- They sit directly in `patches/` (no subfolders) and are named `<id>.<repo>.patch`. They apply in filename order.
- Paths are relative to the Trio repo root, for submodules too (`OmnipodKit/...`). That's what lets the browser build apply them.
- The lines at the top record what the patch was exported from. `git apply` ignores them.

### Adding a patch, or updating one from its PR

If the PR's branch is based on what `dev` has or pins, export it directly. `<base>` is the commit the branch forked from:

```bash
scripts/my-dev-patches.sh export <id>.<repo>.patch <repo dir, or "."> <base> <head>
```

If it isn't, as with OmnipodKit#217, adapt it in a clean checkout:

1. Get the PR's change onto the pinned commit. In the submodule, run `git cherry-pick -n <commits>`, or for an existing patch, `git apply --3way -p2 ../patches/<file>`.
2. Fix conflicts, and make it build.
3. Export the working tree. For a submodule the base is `HEAD`:

   ```bash
   scripts/my-dev-patches.sh export <id>.OmnipodKit.patch OmnipodKit HEAD
   ```

4. Put the checkout back to clean, then run `scripts/my-dev-patches.sh check`.

An export of the working tree contains everything changed in that repo, so have only that one patch applied there.

Then update the patch's entry above, and commit the patch file and this file together.

### Removing a patch

Delete its files from `patches/` and move its entry to Retired.

## Merging a newer dev into my-dev

In Claude Code, use the `sync-my-dev` skill (`/sync-my-dev`). By hand:

1. `git fetch upstream && git merge upstream/dev`. This shouldn't conflict, because `my-dev` doesn't change any of `dev`'s files.
2. Remove patches that landed upstream.
3. Update the submodules, then run `scripts/my-dev-patches.sh check`. If a patch no longer applies, adapt it as described above.
4. Run `scripts/my-dev-patches.sh verify`, update **Last synced**, commit, and push.
5. Apply, build, and run on the phone.

A patch can apply cleanly and still not compile, so only a build proves it.

## Xcode Cloud builds

`my-dev` is built in Xcode Cloud and uploaded to internal TestFlight, replacing the GitHub Actions browser build. Full runbook: [docs/XCODE_CLOUD.md](docs/XCODE_CLOUD.md). Recon notes: [docs/xcode-cloud-recon.md](docs/xcode-cloud-recon.md).

- **What's on `my-dev` for it:** `ci_scripts/` (post-clone, pre-xcodebuild, post-xcodebuild and a helper) and the two docs. No app or submodule source changes. Like this file, these exist only on `my-dev`, so keep them out of patch branches.
- **Signing:** Apple-managed automatic signing. The scripts generate the gitignored `ConfigOverride.xcconfig` from Xcode Cloud's `CI_TEAM_ID`, so no team ID or secret is committed.
- **Workflow:** `Trio TestFlight`, branch `my-dev`, manual start (a schedule comes later), archive → TestFlight internal group.
- **Updating:** after the merge steps above, push `my-dev`, then start the workflow in Xcode (Report navigator → Cloud). Keep TestFlight auto-updates off on the phone, so I choose when a new build gets installed.
- **Fallback:** the GitHub Actions browser build and its secrets stay untouched until two Xcode Cloud builds have worked.

## Local setup notes

- `origin` is `ssabo/Trio`, and `upstream` is `nightscout/Trio`.
- Xcode rewrites `*.xcscheme` and `*.xcstrings` when it builds. Don't commit those changes.
