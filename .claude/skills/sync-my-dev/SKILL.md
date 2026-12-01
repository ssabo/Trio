---
name: sync-my-dev
description: Merge the latest Trio `dev` into the personal `my-dev` branch, drop patches that have landed upstream, and update MY-DEV.md. Use when the user asks to sync, update or refresh my-dev with dev, or says a patch was merged upstream and should be cleaned up.
---

# Sync my-dev with dev

`my-dev` is the user's personal build branch: Trio `dev` plus the patches listed in `MY-DEV.md`. This skill merges a newer `dev` into it, removes patches that landed upstream, and records the sync in `MY-DEV.md`.

Read `MY-DEV.md` first. It has the patch table, the submodule overrides, and the "Last synced" line this skill updates.

## 0. Preconditions

- The working tree must be clean (`git status --short` is empty). If not, stop and ask.
- Find the `dev` to merge:
  - If a remote points at `nightscout/Trio` (usually `upstream`), use `<that remote>/dev`.
  - Otherwise use `origin/dev`. In that case the user is expected to have synced their fork's `dev` with upstream first. Mention that you're assuming it.
- Turn on rerere so conflict resolutions get reused: `git config rerere.enabled true`.

```bash
git fetch origin my-dev dev    # plus: git fetch upstream dev, if that remote exists
```

Work on a branch whose tip is `origin/my-dev`: either `my-dev` itself, or, in a cloud session, the session's assigned branch reset to `origin/my-dev`. Check with `git rev-parse HEAD origin/my-dev`.

Below, `DEV` is the `dev` ref you picked and `LAST` is the sha from the **Last synced** line in `MY-DEV.md`.

## 1. Survey before merging

Run these and keep the results for the report:

```bash
git rev-list --count HEAD..DEV          # how far dev is ahead
git log --oneline DEV..HEAD             # what's only on my-dev
git diff LAST DEV -- .gitmodules OmnipodKit   # did dev move a patched submodule?
```

**Find patches that landed upstream.** For each row in the "Applied patches" table that lives in Trio, check both of these:

```bash
git fetch origin <patch branch>
git merge-base --is-ancestor origin/<patch branch> DEV && echo landed
git log --oneline LAST..DEV --grep "from ssabo/<patch branch>"
```

A patch has landed if the branch tip is an ancestor of `DEV`, or a `Merge pull request #N from ssabo/<patch branch>` commit is in `DEV`. Note the PR number.

If neither check finds it but the user says it's merged, it was probably squash-merged. Confirm by looking for the patch's change in `DEV` (`git log DEV -S '<a distinctive line>'`) before treating it as landed.

For a submodule patch, it has landed when its upstream PR is merged and `DEV` pins a commit that contains it. Check inside the submodule with `git merge-base --is-ancestor <patch commit> <dev's pin>`.

**If `dev` moved a submodule that `my-dev` overrides** (the diff above isn't empty, and the patch hasn't landed), stop and tell the user. The patch branch has to be brought up to the new pin first (see `MY-DEV.md`). This skill doesn't do that.

## 2. Merge

```bash
git merge --no-ff DEV -m "Merge dev into my-dev"
```

A patch that landed upstream comes in with this merge. Don't revert it, and don't merge its branch again.

If there are conflicts:

- **`.gitmodules` / the `OmnipodKit` gitlink:** keep the fork URL and the patch's pin, unless that patch landed upstream. In that case, take `dev`'s URL, branch and pin.
- **`Localizable.xcstrings`:** keep both sides' keys. Check that the result is valid JSON (`python3 -m json.tool <file> >/dev/null`).
- **`MY-DEV.md` and `.claude/skills/sync-my-dev/`:** these only exist on `my-dev`, so keep `my-dev`'s side.
- **Anything else:** if a patch file conflicts with a `dev` change, show the user both sides and ask, unless the fix is obvious. Then `git add` and `git commit --no-edit`.

## 3. Verify

```bash
git diff --stat DEV HEAD
```

The diff should contain only:

- the files of the patches still in the table,
- `MY-DEV.md`, and
- `.claude/skills/sync-my-dev/`.

If a landed patch's files still show up, or files from no listed patch show up, investigate before going on. One cause is a squash merge that upstream changed during review.

Also check that the submodule pins are what the "Submodule overrides" table says: `git ls-tree HEAD OmnipodKit` and `git ls-tree DEV OmnipodKit`.

## 4. Update MY-DEV.md

- **Last synced:** today's date, the short sha of `DEV`, and `APP_DEV_VERSION` from `Config.xcconfig` (`grep APP_DEV_VERSION Config.xcconfig`). Keep the existing wording, for example:
  `**Last synced with `dev`:** 2026-11-30, nightscout/Trio `dev` at `4660d98` (APP_DEV_VERSION 1.0.2.102)`
- **Each landed patch:**
  - Delete its row from "Applied patches".
  - Add a row to the top of "Retired branches": `| ssabo/<repo> `<branch>` (`<patch id>`) | Landed upstream: [nightscout/Trio#N](https://github.com/nightscout/Trio/pull/N) was merged into `dev` on <date>. `my-dev` now gets it from `dev`. |`
  - For a submodule patch, also delete its "Submodule overrides" row.
- Update any "Upstream status" cells you learned about. Don't guess.

Edit the table rows with a short script, not by hand. Assert that each row you're removing matches exactly once. Then review `git diff HEAD -- MY-DEV.md`.

Commit:

```bash
git add MY-DEV.md && git commit -m "MY-DEV.md: sync with dev, retire <patch ids>"
```

Leave out "retire …" if nothing landed.

## 5. Push

- Push the work branch: `git push -u origin <branch>`.
- Only update `my-dev` when the user asked for it, and only as a fast-forward:

  ```bash
  git fetch origin my-dev
  git merge-base --is-ancestor origin/my-dev HEAD && git push origin HEAD:my-dev
  ```

  Never force-push `my-dev`. If the fast-forward check fails, someone pushed to `my-dev` in the meantime. Merge `origin/my-dev` in and check again.
- If `my-dev` was fast-forwarded, a PR from the work branch would be empty, so don't open one. If the user wants to review first, open a draft PR from the work branch into `my-dev` instead of pushing `my-dev`.

## 6. Report

Tell the user:

- how many commits came in from `dev`, and whether there were conflicts and how you resolved them,
- which patches landed and were retired, with their upstream PR numbers,
- what is still different from `dev` (the step 3 diff, in one line per patch),
- the new "Last synced" values, and
- that you didn't build it, unless you did. After pulling, they should run `git submodule sync --recursive && git submodule update --init --recursive` before building in Xcode.

Then list the loose ends:

- fork PRs for retired patches that can now be closed (the "Fork PR, for viewing only" links in the removed rows),
- patch branches still on an older `dev` (`git rev-list --count origin/<patch branch>..DEV`). `MY-DEV.md` says to merge `dev` into them. This skill doesn't change them unless asked, and
- any submodule whose pin `dev` moved.
