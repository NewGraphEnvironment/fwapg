# Code-check round 13 (#62): ea54b99's comment rewrites, and the claim table at round 12's fix

## Checklist read

- `code-check-infra.md`: in full.
- `code-check-python.md`: in full.
- `code-check.md`: the prose of all fourteen H3s under `## Mechanisms`, with `|` table rows and `<!-- evidence -->` blocks left out. Nothing outside Mechanisms was read (25 headings not read).
- `code-check-shell.md`: by heading. Read: "Two bash 3.2 traps under `set -u`" (and "Quoting", which that read ran into; it does not apply), "A second `trap … EXIT` replaces the first", "A `local` statement cannot read a variable it is assigning in the same statement", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN" (and "`git worktree prune` …" and "`git push --porcelain` …", read in passing, not applicable), "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE" (and "A list read page by page …", in passing). About 105 other headings not read.
- `code-check-r.md`, `code-check-spatial.md`: index only. ea54b99 changes comments in a shell script and planning text, no R, SQL or spatial code.

`ssn_build.sh` was read in full at HEAD (ea54b99), as were `review-round12.md` and `review-enumeration.md`. `git show ea54b99` was read in full: its script hunks touch comment lines only (25-28 and 52-54 old, 52-53 new).

Index, diff and changed files read from file.

## Findings

No finding.

## Task 1: ea54b99's two comment rewrites

**Handler comment, lines 52-53:** "first, so that neither a signal nor a reader of stdout that has gone (a closed tee, head) stops the handler before its line and exit "$final"". Holds.

- "first": `trap '' PIPE HUP INT QUIT TERM` is the function's first command (line 54), before `local` (55) and `set +e` (58).
- A signal: rounds 8, 9, 11 and 12 measured TERM, QUIT, HUP and INT landing inside the handler, sent to the script and to the group. Every one gave `$final`, a line and the lock released. Round 12 also measured a delay inserted right after line 54, with TERM, QUIT and INT landing there: rc 1, line, lock released.
- A gone reader: with PIPE ignored, the handler's only stdout write (line 73) fails with EPIPE into `2> /dev/null || true`. Its other output goes to runs.log (72) or into `$( )` (70, 71). Round 12's `| head -1` and `| true` rows (the handler meets the closed pipe) gave `$final`, a line and the lock released. Its `v_nopipe.sh` showed that without the ignore the handler is stopped at line 73, after the line and before `exit "$final"` (rc 0). That is the stop the comment says the ignore prevents. "Before its line and exit "$final"" covers that case, so the clause round 12 found false is gone and nothing false replaced it.
- **The scope of "a signal" (checked, not a finding).** Read alone, "a signal" covers every signal, and one outside line 54's list does stop the handler. Measured with a toy under `/bin/bash` 3.2.57: an EXIT handler opening with the same `trap ''` list, then `sleep 2`, then a line and `exit 7`. TERM sent during the sleep gave rc 7 and the line. USR1 gave death by signal (158 as the parent's shell reports it) and no line. Neither the script's comments nor the table claim more, though, for three reasons. The comment heads the line that names the list. The header's not-covered list already names "any other signal", kill -9 and "a signal in the moment before the handler's first command". And round 12 read the previous wording, "a signal must not stop the handler", within the same scope. This is the accepted "any other signal" tradeoff, not a new claim.

**Header, lines 26-27:** "a signal in the moment before the handler's first command". Holds as an exclusion, and it now covers round 12's finding 2: a run that exits on its own and meets a single signal in that moment. The table's 24-28 row and the enumeration's round-11 bullet were updated to match.

**The reflow (lines 25-28)** only rewrapped the text. Old and new list the same six exclusions in the same order. The only change in words is "a second signal before" becoming "a signal in the moment before". The parenthetical "(the handler says so on stderr)" still belongs to "a runs.log that cannot be written", and that clause is unchanged.

## Task 2: the claim table "Every claim in ssn_build.sh's comments, at round 12's fix"

Every row's line range was re-derived against ea54b99. So was every line number in an evidence cell:

- the ignore is line 54 and `set +e` is line 58;
- the pid write is line 90 and the traps are lines 91-96;
- the version check is lines 115-116, before the DROP TABLE on line 120;
- the exclusions are lines 24-28, with the `.ssn` one on line 28;
- the `.ssn` removal (65) comes before the lock's (66);
- the two-`-f` `$PSQL` is line 128;
- `ssn/README.md` lines 7 and 9 name `data/sites.csv` and `data/nechako.ssn`.

| line | verdict | note |
|---|---|---|
| 4-6 | holds | `name=nechako` (30), `wscode=100.567134` (31); `ssn/README.md` and `ssn_sites.R` exist |
| 8 | holds | no positional argument is read |
| 10-14 | holds | run order and outputs unchanged since round 12 |
| 16-17 | holds | exits 2 on lines 37 and 86, both before the EXIT trap on 91 |
| 17-18 | holds | with lines 24-28's exclusions, which now include any signal in the moment before line 54 |
| 18-20 | holds | unchanged code; round 12's rows |
| 20 | holds | traps 92-95 set 129, 130, 131, 143 |
| 20-21 | holds | round 7; round 12 re-ran `head -1` (141) and closed stdout (1) |
| 21-22 | holds | round 8 |
| 22-23 | holds | `[ "$final" -eq 0 ] \|\| rm -rf` on 65; the unremovable case is line 28 |
| 23-24 | holds | row 15; round 12 re-ran it (`r_exit=0`) |
| 24-28 | holds | stated as outside; line 54 is the handler's first command |
| 32-33 | holds | `../README.md:337` gives 17-18 GB at 21,700 on the fork; findings.md lines 55 and 64 give 5,455 lines |
| 42-45 | holds | traps 91-96 follow the pid write on 90; the handler ends with `exit "$final"` (74) |
| 49 | holds | `logline` on 50: `grep -o` prints nothing when the field is absent |
| 52-53 | holds | Task 1 above; the claim cell matches the comment |
| 56-57 | holds | `set +e` on 58; round 10 |
| 59-60 | holds | round 6; `echo > /dev/null` on 61 |
| 62-64 | holds | 65 before 66 |
| 67-69 | holds | rows 15 and round 6; the subshell on 153 writes `r_exit` |
| 77-79 | holds | lock path on 80 under `../data/ssnbler`; fwapg#63 |
| 98 | holds | `grep -qv '\|t$'` on 103 |
| 109-110 | holds | `rm -rf` on 111; README lines 7 and 9 |
| 113 | holds | 115-116 before 120 |
| 122 | holds | round 2's test |
| 126 | holds | line 128 |
| 139-140 | holds | findings.md line 65, "22 sites each snapped onto its own segment" |
| 151-152 | holds | row 15; line 153 |

**Comment lines the table misses: none.** A `grep -n '#'` at HEAD gives these comment lines: 1 (the shebang), 4-28 (7, 9 and 15 a bare `#`), 32-33, 42-45, 49, 52-53, 56-57, 59-60, 62-64, 67-69, 77-79, 98, 109-110, 113, 122, 126, 139-140 and 151-152. Every range is a row. The only other `#` characters are the parameter expansion on line 70 and the shebang.

## How this round tested

No exit path was re-run, since ea54b99 changes no code. The one probe was a 6-line toy script in my scratch directory, run under `/bin/bash` 3.2.57 and since deleted. It touched no repo file and no database. The checkout is unchanged (`git status --short` empty before this file was written; `git worktree list` shows only the checkout).

No defect inside ea54b99; every claim-table row holds.
