# Code-check round 4, branch 19-check-every-watershed-group-with-the-fix (round 3's fixes, c345709..19fb646)

## Checklist read

- code-check-infra.md: in full (prose; `|` table rows skipped).
- code-check-python.md: in full.
- code-check-shell.md: 7 of 77 headings read: "`grep -c` prints the count AND exits 1 when it is zero", "BSD vs GNU sed/grep portability (macOS hits this constantly)", "awk `==` compares version strings as numbers, so `1.1` matches `1.10`", "macOS `/usr/bin/awk` aborts when a regex meets a byte slice that cuts a multibyte character", "Two bash 3.2 traps under `set -u`", "Reading a file line-by-line drops the last line without a trailing newline", "A second `trap … EXIT` replaces the first". 70 not read.
- code-check-r.md: 0 of 136 headings read (round 3's fixes hold no R; the one `sort` heading is R's `sort()`). 136 not read.
- code-check-spatial.md: 0 of 101 headings read (no spatial change in round 3's fixes). 101 not read.
- code-check.md: the prose of all 14 H3s under `## Mechanisms` (table rows and evidence blocks skipped); 0 of the 25 other headings read.

Executed: one `grep -vc '^#\|^name,'` on scratch copies of the manifest (full: 253; header-only: prints 0, exit 1) under both this Mac's `/usr/bin/grep` (BSD 2.6.0, `\|` works) and the shell's grep; the new `$2 == 0` awk over a scratch copy of the real `sweep_outlets.tsv` (prints nothing; every row has 10 fields); the new stations `END` block under `/usr/bin/awk` with and without `stfile` (`[20][0]` and `[][]`). Nothing else was run.

## Each round-3 fix, both directions

| fix | refuses what it should | alters or refuses a valid full export, run or report |
|---|---|---|
| export 99, `awk '!seen[$1]++'` on the subset list | a basin given twice is exported once | no: groups come from `SELECT DISTINCT`, the seven default basins are distinct, order kept |
| export 122-124, `$2 == 0` on the outlet rows | a subset with 0 tree lines dies before any GeoPackage or the manifest is written (`0` is strnum, so the compare is numeric) | no: the real 253-row TSV prints nothing. An empty `lines` field would compare as a string and pass, but `NF == 10` and `count(*)` make that unreachable |
| report 214, manifest has rows | header-only manifest: `grep -vc` prints 0 (exit 1 inside a `[` operand, which `set -e` ignores), refused before the trap and mktemp | no: 253 counted on the real manifest; same predicate as the `want[]` loader |
| report 229, `FILENAME == ARGV[1]` | empty manifest no longer swallows the log lines (and 214 now refuses it first anyway) | no: ARGV[1] is the literal manifest path, which FILENAME equals |
| report 246-250, 264, 275, stations column | absent file: empty column and a stderr line, no longer 0 | no: with the file present the output is byte-for-byte the old `nst[] + 0`. The file's real shape (no header, `GROUP,count`, 104 groups) matches the comment's claim that a group absent from it holds none |

## Findings

- **[severity: fragile]** extras/mainflow_tree/ssnbler_sweep.sh:247 — The round-3 fix covers the station file being absent, but not the same mistake one step over. The test is `[ ! -r "$stations" ]`, so a station file that exists but is empty (left behind when a failed redirect produced it), has only a header, or uses another delimiter (a tab: `split(st, sv, ",")` then makes the key `OKAN\t20`) passes the check. In each case `nst[]` ends up empty or keyed wrong, and `nst[m[4]] + 0` writes 0 for every group, with no message on stderr. That is the output round 3 fixed. Now that the comment at 244-245 says a group missing from the file holds none, the `+ 0` is only correct if the file is complete and well formed, and nothing checks that. The producer is not in the repo (findings.md, "Station priority": it was made by hand and is gitignored), so the file's shape is a third party's fact. The comment's "never 0" holds only for a missing file. A cheap guard: `-s` instead of `-r`, and refuse or warn when the file gives no key that matches any manifest group (count the `nst` keys that hit a `group` row in `END`). This fails toward a plausible wrong value, not toward a refusal.
  - **Rule:** code-check.md "Zero-length, empty, and unset are three different things"; code-check.md "A guard that fails toward pass"

## The session's enumeration

I re-read it against the three files at 19fb646. No place where an empty, absent, unmatched or zero value is used as a real answer is missing from it, apart from the finding above, which is the one row whose "guarded" verdict (stations: "empty column, said on stderr") is narrower than the code: it holds for a missing file and not for an empty or malformed one. Rows I checked and agree with: `report`'s second awk (`FNR == NR` on stdin). It is held by the `-s` at 240, and against a `sort` failure by `pipefail` on the `sort | awk || { …; die; }` pipeline. Also checked: `row()` and `last_exit` with a short manifest row (rerun, never done), and `run_list`'s md5 and line-count comparisons. The same goes for `ssnbler_check.sh`'s `${n:-0} -gt 0` and its `?`/`not run` placeholders, and for `ssnbler_outlets.sql`'s aggregate over an empty `classed` (one row of zeros, now refused at sweep 123).

index, diff and changed files read from file

## Enumeration by the session, after round 4 (2026-12-15)

Round 4's finding is inside round 3's fix (the stations column). The candidate set is every state the station
input can be in, each run through `report` on a scratch copy after the fix:

| state | result |
|---|---|
| absent | column empty, said on stderr |
| present, empty | refused |
| header only (`grp,count`) | refused, the line named |
| tab-separated | refused, the line named |
| CRLF line endings | refused, the line named |
| well formed, naming none of the manifest's groups | refused |
| well formed, naming some | counts for those, 0 for groups it does not list (it lists only groups holding a station), empty for basins |

Round 4 found nothing else missing from the enumeration after round 3 (the 81 grep hits over the three files).
