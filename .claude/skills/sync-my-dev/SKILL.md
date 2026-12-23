---
name: sync-my-dev
description: Merge the latest Trio `dev` into the personal `my-dev` branch, check that the stored patch files still apply, drop patches that have landed upstream, and update MY-DEV.md. Use when the user asks to sync, update or refresh my-dev with dev, or says a patch was merged upstream and should be cleaned up.
---

# Sync my-dev with dev

`my-dev` is the user's personal build branch: exactly Trio `dev`, plus patch files in `patches/`, the tracker `MY-DEV.md`, and scaffolding. Patches are applied only right before a build. **Never commit an applied patch, a submodule pin or a `.gitmodules` change to it.**

Read `MY-DEV.md` first. It has an entry per patch (with one part per repo), the patch file rules, and the "Last synced" line.

## 0. Preconditions

- `git status --short` is empty. If patches are applied, run `scripts/my-dev-patches.sh unapply`. If anything else is changed, stop and ask. Don't use `unapply --force` without asking.
- Work on a branch whose tip is `origin/my-dev`: `my-dev` itself, or in a cloud session, the assigned branch reset to `origin/my-dev`.
- `DEV` below is `<remote>/dev` for the remote that points at `nightscout/Trio` (usually `upstream`). With no such remote, use `origin/dev` and say you're assuming the fork's `dev` is current.
- `LAST` is the sha from the **Last synced** line.

```bash
git fetch origin my-dev dev    # plus: git fetch upstream dev, if that remote exists
```

## 1. Find patches that landed

- **Trio part:** landed if its upstream PR is merged and `DEV` has the change. Check `git log --oneline LAST..DEV --grep "from ssabo/<branch>"` and `git log DEV -S '<a distinctive line>'` (it may have been squash-merged).
- **Submodule part:** landed only when its upstream PR is merged **and** the commit `DEV` pins contains it. Check the content, not only ancestry, since kits get backported by cherry-pick.

Also check whether each upstream PR has commits newer than the entry's "Matches upstream PR at".

## 2. Merge

```bash
git merge --no-ff DEV -m "Merge dev into my-dev"
git submodule sync --recursive && git submodule update --init --recursive
```

This shouldn't conflict. If it does, `dev` started using one of the scaffolding paths, or something was committed that shouldn't have been. Stop and look.

## 3. Check the patches

Delete the files of landed patches from `patches/`, then:

```bash
scripts/my-dev-patches.sh check
```

If a patch doesn't apply, adapt it following "Adding a patch, or updating one from its PR" in `MY-DEV.md`. Fix it yourself when the resolution is obvious. Otherwise show the user both sides and ask. Then get the checkout clean and run `check` again.

If an upstream PR has newer commits, tell the user. Bring them into the patch only if asked.

## 4. Update MY-DEV.md and commit

- **Last synced:** today's date, the short sha of `DEV`, and `APP_DEV_VERSION` from `Config.xcconfig`. Keep the wording.
- **Landed:** move the entry to "Retired", with the upstream PR link and merge date. If only one part landed, keep the entry and remove that part.
- **Re-exported:** update "Made against", "Matches upstream PR at" and "Customized for my build".
- Update any status you learned about. Don't guess.

```bash
git add MY-DEV.md patches && git commit -m "MY-DEV.md: sync with dev"
scripts/my-dev-patches.sh verify DEV
```

`verify` must pass before pushing.

## 5. Push

Update `my-dev` only when the user asked for it, and only as a fast-forward. Never force-push it.

```bash
git fetch origin my-dev
git merge-base --is-ancestor origin/my-dev HEAD && git push origin HEAD:my-dev
```

If the check fails, someone else pushed. Merge `origin/my-dev` and check again. If the user wants to review first, push the work branch and open a draft PR into `my-dev`.

## 6. Report

- how many commits came in from `dev`,
- which patches apply unchanged, which you had to adapt and how, and which were retired,
- upstream PRs with commits the patch files don't have, and fork PRs that can be closed,
- the new "Last synced" values, and
- that you didn't build it, unless you did. Applying cleanly doesn't prove it compiles.
