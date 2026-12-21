# Code-check round 3, branch 19-check-every-watershed-group-with-the-fix (e8be862...HEAD, HEAD c345709)

## Checklist read

- code-check-infra.md: in full (prose; `|` table rows skipped).
- code-check-python.md: in full.
- code-check-shell.md: 27 of 77 headings read: "`sed 1d f1 f2 f3` strips only the FIRST file's header", "`sed -n '/X/,$d' file` prints nothing at all", "Reading a file line-by-line drops the last line without a trailing newline", "Two bash 3.2 traps under `set -u`", "`mktemp` template needs enough X's, and a failed `mktemp` leaves an empty var", "BSD vs GNU sed/grep portability (macOS hits this constantly)", "On this Mac `stat` and `date` are GNU, so the same flag letter means something else", "A value validated with one numeric grammar and consumed with another", "`wait` with no argument waits for every background job in the shell", "`if ! cmd; then rc=$?` captures the negation, not the command", "psql does not interpolate `:'var'` inside a dollar-quoted string, and `\quit N` exits 0", "A second `trap … EXIT` replaces the first", "A `local` statement cannot read a variable it is assigning in the same statement", "`grep -c` prints the count AND exits 1 when it is zero", "macOS `/usr/bin/awk` aborts when a regex meets a byte slice that cuts a multibyte character", "macOS `sed` dies on an invalid byte, and GNU sed misparses it", "A variable in a sed replacement is parsed, so its `\` and `&` are not literal", "`exit` inside a loop condition ends the shell, not the test", "A failed `cd` lets every later command run in the directory you were already in", "awk `==` compares version strings as numbers, so `1.1` matches `1.10`", "`gh api` prints an HTTP error's body on stdout and exits 1, ignoring `--jq`", "Put cleanup on the EXIT trap, not RETURN: a shell killed by a signal never runs RETURN", "`for x in $(cmd | grep … || true)` hides a failing `cmd`", "A sed/awk range can run to EOF", "`a && b || c` runs `c` when any step before the `||` fails", "`pipefail` fails `cmd | head -N | grep -q` on SIGPIPE", "A list read page by page repeats an item when the list grows between pages". 50 not read.
- code-check-r.md: 5 of 136 headings read: "`paste()` with a zero-length argument returns length ONE, not zero", "`identical()` on two reader results tests the reader, not the file", "`sort()` and `order()` collate by `LC_COLLATE`, so a canonical form is locale-dependent", "`as.integer(\"NaN\")` is `0`, and `as.integer(NaN)` is `NA`", "Postgres row order is never fixed unless the query fixes it, so a pick, a float sum and a presence check can each depend on it"; "Rscript reads a script as it runs, so never edit a script while a run of it is in flight" read in part. 130 not read.
- code-check-spatial.md: 6 of 101 headings read: "A GeoPackage is a SQLite database, and that leaks in three ways", "The same leak reaches R and OGR SQL, and a GeoPackage's bytes are not its content", "Restoring a GeoPackage from a copy: refuse sidecars before the first read, delete them before the copy-back", "`sf::gdal_utils()` does not raise when GDAL cannot open the source", "A GDAL failure partway through `sf::st_read()` returns the rows read so far, with only a warning", "An ogr2ogr load's column order depends on whether it was the database's first". 95 not read.
- code-check.md: the prose of all 14 H3s under `## Mechanisms` (table rows skipped), "A guard that fails toward pass" and "Zero-length, empty, and unset are three different things" in full; 0 of the 25 other headings read.

Nothing was executed beyond one `awk 'BEGIN{...}'` one-liner (an absent awk array key plus 0 prints 0). Reads, grep and git only.

## The mechanism

Rounds 1 and 2 share one assumption: **a derived value that came back empty, absent or unmatched is consumed as if it were an answer**, because the consumer has no third state for "nothing came back". Round 1: a "done" status computed from fewer inputs than the decision depends on (name and build only), so an absent md5/expected/area match read as "same run"; a narrowed selection read as "the whole manifest is these rows". Round 2: an empty subset list read as "replace nothing", then `NR == FNR` read the empty first file as "the second file is the first", and a count check compared 0 with 0. The shapes are: an empty first file under `NR == FNR`; two counts that agree because both sides are zero or empty; an empty string compared with another empty string; an absent awk key that `+ 0` turns into a real 0; a `[ ... ]` whose operand is an empty command substitution; a default that fires when an input file is missing.

## Enumeration

Every list, count, string, file or awk/grep result derived from an input and then trusted, walking each file top to bottom (line numbers at c345709).

### ssnbler_sweep.sh

| line | derived value | could be empty / unmatched / zero | verdict |
|---|---|---|---|
| 33 | `cd "$(dirname "$0")"` | cd fails | guarded: untested `cd` under `set -e` |
| 45-49 | `narrowed`, `basins`, `groups_only` from `SWEEP_GROUPS`/`SWEEP_BASINS` | both set and empty | guarded: 49 refuses. Set-but-empty also refuses `run`/`report` (toward refusal) |
| 61 | `md5_of` output | missing file gives "" | guarded at each caller (below) |
| 70-77 | `estimates` fields | `n` empty gives k=0, a plausible small estimate | guarded: every caller passes a manifest or SQL `lines` checked non-empty against the GeoPackage first (139, 193-194) |
| 84-86 | `sweep_subsets.txt` group lines | psql fails; tree empty; no code matches | psql failure aborts (pipefail, set -e). Empty tree: only basins remain, and their export dies at `n=0` (toward refusal). No match: 94-97 (round-2 fix) |
| 87-90 | basin lines | non-digit code; a digit code matching no tree line (`10` for `100`); a code given twice | non-digit refused (88). Zero-line code: refused only at its own export in the loop (134, via `ssnbler_check.sh` `n=0`), after the earlier subsets' files were rewritten; the manifest is not moved, so those local files then fail their md5 (fails safe; round 2 accepted this state for a failed export). Twice: two manifest rows, second wins in `row()` and `want[]`, CSV shows the row twice; no wrong value |
| 94-96 | every `SWEEP_GROUPS` code names a subset | `$c` used as a grep regex: a code with `.` matches another selected group's line | toward pass only for a code holding a regex metacharacter beside a real code (`"LSKE L.KE"`), which then is ignored instead of refused; no write follows from the ignored code. Not raised. `*` is glob-expanded by the unquoted `for` and refused |
| 97 | subsets non-empty | empty | guarded |
| 104-106 | `build` | psql fails; NULL aggregate on an empty tree gives "" | psql failure aborts (`local` on its own line, so the assignment's status counts). Empty tree cannot reach a write (above) |
| 112-115 | `sweep_outlets.psql` | empty subsets | guarded by 97 |
| 116 | `sweep_outlets.tsv` (rows with 10 fields) | psql fails; a row missing | psql failure aborts (pipefail); a missing row caught by 117 |
| 117 | outlet row count = subset count | both 0 | guarded: 97 makes the subset side non-zero. Names match by construction (`\set name` per subset) |
| 117 | per-row `lines` | a subset with 0 lines passes (the check counts rows, not lines > 0) | as row 87-90: refused later, at its export, after earlier writes; fails safe |
| 120-122 | manifest header build = `build` | manifest empty or headerless: `head`/`sed` gives "" or the line unchanged | guarded: mismatch refuses. Manifest absent: a narrowed export writes a new manifest of its rows only (by design, "to try the sweep small") |
| 125-126 | merged rows | empty first file | guarded: `FILENAME == ARGV[1]` (round-2 fix) and 97 |
| 133-147 | export loop over subsets | a child reading the loop's stdin would swallow later subsets, and nothing compares rows written with subsets | guarded by inspection: `ssnbler_check.sh` under `SSNBLER_EXPORT=only` runs ogr2ogr, ogrinfo, awk, mkdir and echo, none of which read stdin (no `</dev/null` as in `run_list`) |
| 137-138 | `o`, `lines` | name absent from the TSV gives "" | guarded: 139 compares with the GeoPackage count, which is non-empty for an exported file; both empty needs a missing TSV row and a failed ogrinfo together, and 117 rules out the first |
| 139 | ogrinfo count | ogrinfo fails or its output format changes: "" | toward refusal (`"" = <lines>` false) |
| 141-144 | `est`, `area` | `[ "" -le 120 ]` would read as false and set area=0 | guarded: `printf %.0f` always prints field 4 |
| 145 | md5 in the manifest row | `$(md5_of …)` inside an `echo` argument does not trip `set -e` | guarded: the file was just counted at 139. An empty md5 would never match a runs.log line (always hex) |
| 154-156 | `row()` assignments | name absent; a short row gives empty `outlets`/`area`; duplicate rows | absent: refused (`exit !found`). Short row: `expected=`/`area_step=` tokens match no line, so it reruns and never counts as done (toward rerun, not pass). Duplicates: last wins, consistent with `want[]` |
| 161-166 | `last_exit` | no runs.log; empty md5/outlets/area | no file or no match gives "" (run). Empty argument builds a token no line carries (`gpkg_md5=` always has hex, `expected=` always a number or `-`) |
| 175-177 | SSNbler sha | Rscript fails: "" | toward refusal |
| 179 | list names | list of only comments or empty: grep -v exits 1 | toward abort (pipefail ends the script silently with 1); CRLF or trailing text: "not in the manifest" |
| 184-189 | `gb` vs cap | — | numeric from `estimates` |
| 191-192 | local md5 = manifest md5 | missing file gives "", equal to an empty manifest md5 | only with a truncated row; then 193-194 (`""` vs `lines`) or `ssnbler_check.sh`'s `-s` test refuses |
| 193-194 | `n` = `lines` | ogrinfo fails: `n=""` | toward refusal (lines non-empty) |
| 196-199 | `rc` | — | captured with `|| rc=$?` |
| 208-209 | `report_tmp` | mktemp fails | assignment under `set -e` aborts. bash 3.2's armed-EXIT-trap exit 0 needs an expansion error; every expansion after 209 is set or defaulted |
| 211-217 | fork lines per log | a log with none | caught by 231 |
| 220-230 | lines matching the manifest (`NR == FNR`) | **empty manifest**: every tmp line is read as a manifest line and nothing prints; empty tmp: manifest prints nothing | guarded by 231 (`-s` refuses an empty result). This is the round-2 shape; it fails toward refusal here only because 231 follows |
| 225-226 | `want[n]` tokens | manifest md5/outlets/area empty: tokens `gpkg_md5=` etc. | match no line (dropped), toward refusal |
| 231 | filtered tmp non-empty | — | the guard for both `NR == FNR` awks |
| 233 | `out` | `REPORT_PARTIAL` other than 0/1 | partial in both the shell and awk tests; only 269's `= 1` differs (keeps vs removes a status file on an awk error). Not raised |
| 236-237, 251, 262 | **`stations` column** | **`data/ssnbler/station_groups.csv` absent** | **finding 1**: `nst[m[4]] + 0` prints 0 for every group |
| 239-245 | sorted lines, `line[name]` (`FNR == NR` on stdin) | empty stdin would make the manifest the first file, giving a header-only CSV and exit 0 | guarded by 231 (sort of a non-empty file is non-empty) |
| 256-257 | missing names | — | counted, exit 1 unless partial |
| 258-266 | grabbed fields | absent token gives "" | an empty cell in a row that has a line; `exit=` cannot be confused with `r_exit=` (first match is earlier in the line) |
| 269 | awk status | — | `rm` and die |

### ssnbler_check.sh

| line | derived value | could be empty / unmatched / zero | verdict |
|---|---|---|---|
| 50-67 | arguments and env | — | each validated by regex; `outlets` empty means no expected, logged as `expected=-` |
| 79, 101-103 | `WORKER_TAG`, `workers()` | — | tag always non-empty, includes the absolute path |
| 88-96 | lock holder | `pid` file empty | taken over (existing design) |
| 138 | GeoPackage present | — | `-s` |
| 139-142 | area column check | ogrinfo's exit status on a failed `-sql` was not verified here | in the sweep the md5 makes the file the export's, which has the column; a hand file without it reaches R, which prints `area: failed, ... no upstream_area_ha column` and exits 6, visible in the CSV. Not raised |
| 144-146 | `n` | awk no match: "" | `${n:-0}` refuses with 5 (message says "no tree segments"; toward refusal) |
| 154-158 | `gpkg_md5` | md5 fails | assignment under `set -e` aborts before the run; a runs.log line never has an empty md5 |
| 176-180 | Linux memory listing | `cat` partial failure | in a process substitution, status ignored; END still prints |
| 186-193 | `memory_available` | unreadable | 100, documented (the cap still applies) |
| 197-216 | `sample` (`FNR == NR` on the listing) | empty listing makes the ps output the first file | guarded: ps rows fail the size regex (ppid has no unit), `p[]` stays empty, so `ERR`; three in a row stop the run with 4 |
| 224 | `kb` | non-numeric or 0 | treated as a failed sample |
| 242-243 | `level` | — | numeric by construction |
| 255-268 | `final` | R exit 0/1 without a result line; area on and no `area: ok` | stays 5 |
| 271-276 | grep extracts | absent | `?` / `not run` placeholders; `|| true` |

### ssnbler_check.R (changed lines only)

| line | derived value | could be empty / unmatched / zero | verdict |
|---|---|---|---|
| 76 | `use_parallel` | env unset | serial below 46,340 lines, as before |
| 86 | `no_cores` | `SSNBLER_CORES` empty would give NA | guarded: `ssnbler_check.sh` always exports a validated value |

### sql/ssnbler_outlets.sql

| line | derived value | could be empty / unmatched / zero | verdict |
|---|---|---|---|
| 25-26 | `need_nodes` | — | one row always; `t`/`f` are valid `\if` booleans |
| 44 | `DROP TABLE IF EXISTS sweep_sub` (unqualified) | first subset, no temp `sweep_sub` yet | resolves through `search_path` past `pg_temp`; would drop a permanent `sweep_sub` if one existed. Nothing in the repo creates one; not raised |
| 45-49 | `sweep_sub` | wscode/grp match nothing | `lines` 0, outlets 0, a row still printed (see sweep 117) |
| 54-92 | counts | empty subset | 0s, no error |

## Findings

- **[severity: bug]** extras/mainflow_tree/ssnbler_sweep.sh:234-237, 251, 262 — The comment says the `stations` column is "empty otherwise", but when `data/ssnbler/station_groups.csv` is not readable `stations` becomes `/dev/null`, `nst[]` stays empty, and `nst[m[4]] + 0` writes **0** for every group (an absent awk key plus 0 is 0). The file is gitignored and made on one machine (findings.md), and `report` runs wherever the logs are gathered, so a report run without it copied publishes 0 stations for every group, the same value as a group that truly holds none. The column is how the plan orders and reads the station groups (task_plan.md Phase "Priority", "The CSV gets a `stations` count column"). The same `+ 0` also turns a group missing from the file into 0. That is right only if the file lists every group, which nothing here checks. Printing `nst[m[4]]` without `+ 0` when `stfile` is `/dev/null`, and refusing or warning in that case, would keep "unknown" apart from 0.
  - **Rule:** code-check.md "Zero-length, empty, and unset are three different things" ; code-check.md "A guard that fails toward pass"

No other issues found. The two `NR == FNR` awks left in `report` (220, 239) have the round-2 shape and fail toward refusal only because of the `-s` check at 231. A later edit that moves or drops 231 would bring back an exit-0 header-only report. `sample()`'s `FNR == NR` falls to `ERR` through its size regex.

index, diff and changed files read from file

## Enumeration by the session, after round 3 (2026-12-15)

The mechanism round 3 named: an empty, absent or unmatched value used as a real answer. The candidate set is
every hit of `grep -nE 'NR *== *FNR|FNR *== *NR|\+ 0|:-|\|\| *(echo|true|n=""|[a-z_]+="")|/dev/null|-eq|-gt|-le|-ne|!= *""|= *"\$|\[ -s|\[ -z|\[ -n|count\(|wc -l'`
over `ssnbler_sweep.sh`, `ssnbler_check.sh` and `sql/ssnbler_outlets.sql` (81 lines, comments included), each read in
place. Verdicts that changed code (commit after this round):

| place | empty value | before | now |
|---|---|---|---|
| sweep `report`, stations column | no station file: `nst[...] + 0` wrote 0 for every group | finding (round 3) | empty column, said on stderr |
| sweep `report`, prefilter `NR == FNR` | empty manifest | held only by the later `-s` check | `FILENAME == ARGV[1]` |
| sweep `export`, outlet row count | a subset with 0 lines passes `rows == subsets` | refused only at its own export, after earlier files were rewritten | refused before any file is written |
| sweep `export`, subset list | a basin named twice | duplicate rows | exported once |
| sweep `report`, manifest | no data rows: a header-only report, exit 0 | finding | refused |

Every other hit is guarded: validated by a regex or a `-s`/`-n` test before use (the arguments, `SSNBLER_*`,
`DATABASE_URL`, the subset list, the lock holder, `n:-0` then `-gt 0`), compared against a value that cannot be
empty by then (the md5 and line count against the manifest, the SSNbler sha against the pinned one, the outlet
rows against a non-empty subset list), or a fallback that stops or reruns rather than passes (`sample` reads `ERR`
and stops at 3 failures; R's missing result line is exit 5; an empty `path`, `lines` or `result` is written as `?`).
One fallback passes by design and is documented: `memory_available` reads 100 when it cannot be read, so the
system floor never fires, and the cap still does. `report`'s second awk (`FNR == NR` on stdin) is held by the
`-s` check on the filtered lines just before it.
