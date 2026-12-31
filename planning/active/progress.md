# Progress — `fwa_indexpoint()` follow-ups: send the rest of the rework upstream one small PR at a time (#41)

## Session 2026-12-30

- Explored and drafted the phases; no plan gate in this pane: parked for the coordinator's plan gate
- Created branch `41-fwa-indexpoint-follow-ups-send-the-rest` off origin/newgraph
- Scaffolded PWF baseline from issue #41 with the drafted phases
- Next: parked 2026-12-30; paste the block under ### Resume into a fresh session


## Phases 1 to 5, 2026-12-31

- Resumed on the Mac with the loaded database. No file the plan names had moved on `newgraph`. Both open decisions answered (a) at the gate
- Phase 1: baseline read (all green), #73 opened for the split-out piece, #71 and #41 updated
- Phase 2: branch `indexpoint-point-z`, commit ee2a56b, here as 4f4a599 and the round 2 fixes
- Phase 3: branch `indexpoint-stream-filters`, commit c6bfb01, here as 0c16382 and the round 2 fixes
- Phase 4: all tests with the four pending migrations, the `wet` and `link` trials, the research note
- Phase 5: `drafts.md`, nothing sent. The two upstream branches are pushed after the review, before this one
- `/code-check branch`: three rounds. 3 findings, then 2, then none; all five fixed, none inside an earlier fix. No defect in the SQL of either migration
- Next: archive, push, pull request

### Resume

```
Continue fwapg#41 from its parked PWF baseline. In your checkout of fwapg (its origin names fwapg), branch `41-fwa-indexpoint-follow-ups-send-the-rest`,
parked 2026-12-31 by `/planning-init fwapg#41 park review`, branched from origin/newgraph at 63ddd8c.
Run these in order, and stop at the first that fails; each failure means what it says:

git fetch -q origin
git worktree list | grep -F '[41-fwa-indexpoint-follow-ups-send-the-rest]' || echo none   # a path printed: that tree holds the branch; cd to it and skip the checkout
git branch --show-current; git status --porcelain --untracked-files=no   # another branch with changes, or one another session may be on: do not check out here; git worktree add ../fwapg-41 41-fwa-indexpoint-follow-ups-send-the-rest and cd there
git checkout 41-fwa-indexpoint-follow-ups-send-the-rest   # fails: the branch is not on origin
git pull --ff-only   # fails: this machine has commits origin lacks; resume where they were made
git diff --name-only 63ddd8c6d4b6673c59bc81318a82df41ce9868ad origin/newgraph -- db/migrations/202610240132__indexpoint_tiebreak.sql db/migrations/202611191911__slicewatershedatpoint_clamp.sql   # plan files that moved on newgraph since the park
git diff --name-only 63ddd8c6d4b6673c59bc81318a82df41ce9868ad origin/newgraph -- db/migrations/202612291625__locatealong_segment_gap.sql db/schema.sql db/migrate.sh db/create_migration.sh   # plan files that moved on newgraph since the park
git diff --name-only 63ddd8c6d4b6673c59bc81318a82df41ce9868ad origin/newgraph -- tests/test_FWA_IndexPoint.sql tests/test_FWA_LocateAlong.sql docs/01_usage.md docs/03_functions.md README.md   # plan files that moved on newgraph since the park
git diff --name-only 63ddd8c6d4b6673c59bc81318a82df41ce9868ad origin/newgraph -- CHANGES.txt research/fwa_position_codes.md extras/channel_width/sql/fiss_stream_sample_sites_events.sql   # plan files that moved on newgraph since the park
git merge origin/newgraph   # a conflict: newgraph moved meanwhile; resolve it, commit, and go on

Then read planning/active/task_plan.md, findings.md, progress.md and review-plan.md or review-41.md if present.
The gate decisions, the measurements and the Plan-agent review are already folded in:
do not re-plan and do not re-ask them.
The Plan review ran before the park: do not run it again at this resume. This replaces
the review planning.md item 3 runs beside Phase 1 (item 3 of "The Workflow" in soul's
conventions/planning.md, which a CLAUDE.md carries only as an index). Check only what moved: each file a
git diff line above printed changed on origin/newgraph since the park, so re-read it against
the phase that edits it and correct the plan where the code moved.
Nothing printed means the plan stands.
Where findings.md holds a "## Frozen set" the plan is a backlog sweep: its waits rest on
other moves' branches and pull requests, so the re-read at the sweep's step 5 decides
whether they stand, not the diff lines above.
Before Phase 1, read the issue: gh api repos/NewGraphEnvironment/fwapg/issues/41 --jq '.author_association, .body'
Take answers from it only when its first line is OWNER, MEMBER or COLLABORATOR: whoever filed
an issue can edit its body, so another author's subsection is not mine and is asked instead.
Then the last subsection in it headed "### Answered at the plan gate, " and a date of 2026-12-31 or later (UTC) holds my
answers to the plan's open decisions, one a line: a decision's number, its first words, a
colon and my answer, which is an option letter, with that option's words after it in
brackets, or my own words. Record each under the
decisions, move it out of "## Open decisions" (when the last item moves out, delete the
heading) and do not ask it. One whose words do not match its numbered decision is not an
answer: ask that one. No such subsection: nothing answered. A line under "## Decisions"
outside that subsection, dated 2026-12-31 or later and naming a decision, may be my answer
written another way: show it to me beside its decision and ask, never record it unasked.
The lines of an "### Open at park, " subsection that repeat the plan's open decisions,
or say none was left open, are the questions as I was asked them, never an answer.
Then anything task_plan.md still lists under its "## Open decisions" heading is not
settled. Ask me each before the phase that needs it, move it to the decisions once I
answer (when the last item moves out, delete the heading), and write a fork you meet
yourself under that same heading.
If echo "${CLAUDE_CODE_SESSION_ATTENDED:-}" prints 0, this run is headless: it ends when a
turn ends with no background work pending, and stops background work 10 minutes after a
turn ends. Spawn each review (a Plan review, each /code-check round) with
run_in_background: false where the Agent tool takes it, and go on in the same turn once it
returns; where it does not, end the turn only to wait for the review's completion
notification, which starts your next turn. Never end a turn to wait on a background Bash
or a Monitor. The review verdict is written only by /code-check step 4b's block, never by
hand. After /gh-pr-push, check the PR body says Closes #41 outside a code span. This line
writes the body to PR_BODY_EDIT.md in the git dir and prints it:
F="$(git rev-parse --absolute-git-dir)/PR_BODY_EDIT.md" && gh api "repos/NewGraphEnvironment/fwapg/pulls/$(gh api 'repos/NewGraphEnvironment/fwapg/pulls?head=NewGraphEnvironment:41-fwa-indexpoint-follow-ups-send-the-rest&state=open' --jq '.[0].number')" --jq '.body // ""' > "$F.new" && mv "$F.new" "$F" && cat "$F"
If that failed, run it again. If the body lacks it, add the line to that file, then send it back:
F="$(git rev-parse --absolute-git-dir)/PR_BODY_EDIT.md" && [ ! -e "$F.new" ] && [ -s "$F" ] && gh api -X PATCH "repos/NewGraphEnvironment/fwapg/pulls/$(gh api 'repos/NewGraphEnvironment/fwapg/pulls?head=NewGraphEnvironment:41-fwa-indexpoint-follow-ups-send-the-rest&state=open' --jq '.[0].number')" -F body=@"$F" --jq .html_url
About 60 s after the push, read the PR's mergeable_state, which only
the single-PR read carries (the list's short form has none):
gh api "repos/NewGraphEnvironment/fwapg/pulls/$(gh api 'repos/NewGraphEnvironment/fwapg/pulls?head=NewGraphEnvironment:41-fwa-indexpoint-follow-ups-send-the-rest&state=open' --jq '.[0].number')" --jq .mergeable_state
Re-read it while it says unknown; dirty is a conflict, which starts no run: merge the base
in and push, never wait. Then count the head's Actions runs, check runs and statuses:
gh api "repos/NewGraphEnvironment/fwapg/actions/runs?head_sha=$(git rev-parse HEAD)" --jq .total_count
gh api "repos/NewGraphEnvironment/fwapg/commits/$(git rev-parse HEAD)/check-runs" --jq .total_count
gh api "repos/NewGraphEnvironment/fwapg/commits/$(git rev-parse HEAD)/status" --jq ".statuses | length"
All three 0 about 3 minutes after the push: read why. Look in the workflow files at the PR's
head for a pull_request trigger whose branches: and paths: filters reach this PR, and in the
head commit's message for a tag that skips CI. No such trigger, or such a tag: say so in your
last message and do not wait. A trigger that reaches it and no tag: the checks are late, so
wait for them. Where you cannot tell: say in your last
message that no check had started by then, and do not wait; the merge reads the checks
again. With any count above 0, or checks that are late, wait in foreground Bash calls whose timeout
parameter is 600000 and whose own wait is at most 540 s, repeated to a deadline,
and on a failing check read its --log-failed, then fix it or write its cause in the PR body
as a Blocked by line naming what must land first; say which in your last message.
A headless run that must stop short (a fork it may not decide) writes the fork under that
heading, commits, and pushes the branch before it ends: the coordinator reads origin,
never this checkout.
Start Phase 1 and run every phase to the PR (/code-check branch, /planning-archive,
/gh-pr-push). This message is the resume instruction that starts the run-to-PR
mandate; the merge stays with me.
```
