# mediacat task list

Open work beyond `PLAN.md` (whose Deferred section keeps the planned phase
work). Items come from real cleanups; finished ones are ticked, and a
finished section moves to `## 1. Open issues

- [ ] **TestListColumnsAndSorting fails** (p2) [bug] (added 2026-11-27)
  `go test ./internal/cli -run TestListColumnsAndSorting` fails on charon (2026-11-27, on main as
  it was, before and after `just test` moved to test-progress in 0.20.1): `list_test.go:84: unknown
  durations should sort last: [clip.mp4 song.mp3 broken.mp4 pic.png]`. broken.mp4 (no duration)
  sorts before pic.png; either the sort puts unknown durations ahead of non-media files, or the
  fixture's ffprobe now reads a duration it did not before (FFmpeg changed in the 26.04 upgrade).

## Completed` at the end. Every item has a
priority, `(p1)` high, `(p2)` normal or `(p3)` low, and a category.

Categories: feature bug docs test perf

Reviewed: 2026-11-10

No open items.

## Completed

### 1. Acting on chosen groups without the review screen (completed 2026-11-11)

- [x] **Keep every copy that matches the preferred paths.** (p1) (done 2026-11-11 00:29)
  [feature] `--keep-all-preferred` keeps all copies matching
  `preferred_paths` (and no avoided pattern) and acts on the rest, instead
  of letting later rules pick one. Chosen over leaving such groups
  untouched, which would also have kept their Incoming copies. With it,
  `dupes --trash` does the "only copies outside Sorted" pass directly.
- [x] **Apply saved review decisions without the review screen.** (p1) (done 2026-11-11 00:43)
  [feature] `dupes --review --apply-saved` (or `dupes --apply-decisions`):
  apply the saved choices for the groups found, with the same summary and
  confirmations as review (`--yes` for trash and move). Lets a script or
  another tool prepare decisions and apply them unattended.
- [x] **Import decisions from a file.** (p2) [feature] (done 2026-11-11 00:48) `dupes --decisions
  FILE` (JSON or TSV: group hash, path to keep, action) loaded into
  `review_decisions`, so tools stop writing the table directly; reject rows
  whose group or kept path no longer matches the catalog.
  Done as `mediacat decisions import` (with `list` and `clear`).
- [x] **Limit actions to copies under a directory.** (p2) [feature] (done 2026-11-11 00:13)
  `--only-under DIR` (repeatable): trash, move or delete only copies below
  DIR, never others, whatever the keep rules choose. A guard for "clean up
  Incoming and Unsorted, never touch Sorted".
- [x] **Stash-aware keep rule.** (p2) [feature] (done 2026-11-11 00:36) A `stash` keep rule that
  prefers the copy Stash tracks, and above all a scene's primary file, read
  from the Stash database `stash_config` already points at; with a guard
  that never trashes a scene's primary file. In the cleanup, 79 groups had
  two copies in Sorted where only one was in Stash.
- [x] **Group report by area.** (p3) [feature] (done 2026-11-11 00:55) A summary of the groups by
  where their copies are (`--summary-by DIR`, e.g. "kept copy in Sorted,
  others outside", "2+ copies in Sorted", "none in Sorted") with bytes, so
  a cleanup can be planned before choosing an action. This took a custom
  script over `--export` JSON.
- [x] **Stale "lowercased" comment on path patterns.** (p3) [docs] (done 2026-11-11 00:29)
  `internal/dupes/policy.go` `Policy.PathPrefer` still says the patterns
  are lowercased, but since d9674b3 they match case-sensitively; fix the
  comment so nobody reintroduces lowercasing.
- [x] **Clear applied decisions in one statement.** (p3) [perf] (done 2026-11-11 00:48)
  `catalog.DeleteDecisions` runs one DELETE per key outside a transaction;
  for hundreds of applied groups (434 in the cleanup) batch them with
  `IN (...)` in chunks of 500, as `LoadDecisions` does.

### 2. Trash (completed 2026-11-11)

- [x] **Empty the trash from a script.** (p2) [feature] (done 2026-11-11 01:07) `trash --empty`
  refuses without an interactive terminal (by design). Add an explicit
  `--confirm delete` flag for scripted runs, still refusing without it,
  so an agent or a timer can empty it on a user's explicit request.
- [x] **Empty only older batches.** (p3) [feature] (done 2026-11-11 01:04) `trash --empty
  --older-than 7d`: remove batches trashed more than N days ago and keep
  recent ones undoable, so space can be freed without losing the undo for
  today's cleanup.
- [x] **Show what is in the trash by batch.** (p3) [feature] (done 2026-11-11 01:00) `trash` lists
  batches (date, command, files, bytes) next to the totals, as `history`
  does, so it is clear what emptying would remove.

### 3. Copying between drives (completed 2026-11-11)

- [x] **Copy files with no identical copy elsewhere.** (p2) [feature] (done 2026-11-11 01:15) A
  command that copies the files under a source path whose content has no
  copy on a target volume (full hash, as dupes), to a destination laid out
  by rules (keep the path below the source, or a mapping file), resumable,
  never overwriting (list name clashes instead), stopping before the
  target's free space drops under a margin, logged for undo. Done by hand
  on 2026-11-10 for a USB drive's performer folders (rsync and a plan TSV).
- [x] **Survive drives that drop out.** (p2) [feature] (done 2026-11-11 01:25) scan, dupes hashing
  and actions on a removable drive: on EIO or ENODEV, wait for the device to
  come back, remount it (read-only when asked), and continue the file, not
  fail the run; a `--bwlimit` to read gently. A WD USB drive disconnected
  five times in three hours on 2026-11-10, under scans and copies.
- [x] **Mount removable drives read-only for scans.** (p3) [feature] (done 2026-11-11 01:31) An
  option (or the default for scan and dupes, which only read) to remount a
  removable volume read-only first, so a drop-out cannot corrupt it.
