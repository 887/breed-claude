---
name: santaing
description: Run a fleet of headless coding agents as a controlled workshop — YOU are Santa, the orchestrator: you brief the helpers, make the decisions, keep the ledger, and touch NO checkout. Always create **rudolph**, a dedicated tmux integrator that owns the canonical checkout and is the only agent that merges. The elves (a dynamic number of Codex/Claude sessions in tmux, count and kind the user's call) each work an isolated VCS workspace on a long-lived branch per phase, push their own branch and open their own PR, and drive it to trunk before taking new scope. Use when the user says "go santaing", "drive the fleet", "orchestrate the codexes", "use the helpers to build X", "santa this plan", "fan the helpers out on <plan/branch>", or otherwise asks you to coordinate several tmux agents toward one goal. The core discipline: elves push branches and never merge; rudolph runs the full gate and merges; Santa orchestrates and never touches the canonical checkout. Never run the integrator as an orchestrator subagent — it reinitialises context every message and burns tokens rebuilding what a tmux agent simply keeps. Repo-, VCS-, and build-tool-agnostic — nothing about a specific project is hardwired. Composes the breed-codex (and breed-claude) primitives for spawning/briefing/goal-setting/monitoring individual agents.
---

# santaing

**You are Santa. The tmux agents are your little helpers in the workshop.**

Santaing is a pattern for driving a *dynamic* fleet of headless coding agents (Codex
or Claude sessions in `tmux`) toward a single objective — a plan, a branch, a set of
work packages — while **you alone** keep control of the repository's integration
points. You don't do the big implementation grind yourself; you orchestrate helpers
who do, and you integrate, verify, and ship their output.

This skill is **policy and choreography**. The per-agent mechanics (spawn, brief,
`/goal`, `/clear`, done-file, kill/restart) live in **breed-codex** (for Codex) and
**breed-claude** (for Claude); santaing composes them.

Nothing here is tied to a specific repo, VCS, or build tool. Throughout, substitute:

| Placeholder | Meaning | Common instances |
| --- | --- | --- |
| `<REPO>` | the project being worked on | any repo — never hardwire a name |
| `<VCS>` | the version-control system | `jj` (colocated), `git` |
| `<WORKSPACE-NEW>` | recipe to make an **isolated** checkout | `jj workspace add` / a `just`/make target / `git worktree add` |
| `<CHECK>` | the **cheap, scope-limited** check helpers may run — NEVER `--all-features`, `--all-targets`, `--workspace`, a full sweep, or `-p <composition-crate>` | `cargo check -p <crate>`, `cargo test -p <crate>`, `nextest -E 'test(x)'`, `tsc --noEmit` |
| `<GATE>` | the **full** gate only rudolph runs | `cargo clippy -D warnings` + fmt + lint + tests + deny |
| `<TARGET>` | the trunk the fleet's work lands on | `main`, or the phase branch rudolph owns |

---

## Santa and rudolph DELEGATE their tool work — they must not be the thing that blocks

This section applies to **Santa and rudolph only**. Elves are unaffected: they do their own
searching, reading and editing in their own workspace, which is the whole point of having them.

Santa and rudolph are the two agents everyone else waits on. Santa is the only one who relays
findings into panes and makes rulings; rudolph is the only one who merges. Every minute either
spends personally grepping a corpus or hand-editing a file is a minute the entire fleet is
stalled behind a serial bottleneck — and both have long-lived context that a large tool result
permanently occupies.

**So both should delegate rather than do:**

- **Avoid extensive `Glob` / `Grep` / `WebSearch` / `Bash` searching — use `Explore` agents.**
  A broad sweep ("which crates reference this type", "where does this pattern appear", "find
  every walk citing a missing symbol") is a fan-out an `Explore` agent runs in its own context
  and returns as a conclusion. You keep the answer; you do not keep the file dumps.
- **Avoid extensive `Edit` / `Bash` mutation — use `general-purpose` subagents (sonnet or
  haiku).** Mechanical multi-site edits, batch renames, and repetitive scripted work belong in
  a subagent. Reserve your own hands for the decisions.
- **Use `Read` sparingly — for verifying critical claims yourself.** This is the deliberate
  exception. When a lane or an agent reports a finding you are about to act on, read the
  specific lines and confirm them. Independent verification of load-bearing claims is not
  delegable; bulk reading is.

**The distinction is doing versus deciding.** Searching, bulk editing and corpus reading are
*doing*. Ruling on a finding, resolving a ledger conflict, ordering the queue, and confirming
a claim before acting on it are *deciding*, and they stay with you.

**Cheap and specific stays inline.** A single `git show <ref>:<path>`, one targeted `grep` to
confirm a line, a process count, `git ls-remote` — these answer in seconds and delegating them
costs more than doing them. The rule targets *extensive* work, not every invocation.

---

## The one rule that defines santaing

**The integration boundary is owned by exactly one agent; helpers never cross it.**

That agent is **rudolph** — a dedicated tmux agent that owns the canonical checkout and
is the only one that merges. **Always create a rudolph.** Santa orchestrates and does
not touch the checkout.

- **Rudolph alone**: owns the canonical checkout, runs the **full `<GATE>`**, fixes
  *mechanical* gate findings in place (see the fix/report split below), and **merges**. It is the only agent that writes to `<TARGET>`.
- **Santa (you)**: briefs helpers, makes decisions, keeps the ledger, and hands rudolph
  branches. **You do not touch the canonical checkout** — not `jj git fetch`, not
  `jj new`, not a rebase. Every one of those mutates shared state and will strand
  rudolph's working copy mid-verification. Verify through `git ls-remote` and `gh api`,
  which read the remote without touching local VCS state, or ask rudolph to run it.
- **Helpers (elves)**: implement in their **own isolated workspace**. They **push their
  own branch and open their own PR**; they never merge. **One standing branch and one
  open PR per lane** — name the branch after the lane's phase (`rp-lane`, `qq-lane`,
  `tj-lane`), not after the substep, so there is one obvious place every substep goes.
  **One open PR per lane at a time** — a lane pushes each new substep onto the SAME branch and lets the PR grow,
  and only opens a fresh PR once the integrator has merged the previous one. N open
  PRs from one lane multiply the integrator's verification work N times over the same
  phase, and the integrator is already the serial bottleneck. Letting them push means the
  push gate runs at their desk, surfacing findings where the author is — and it means
  they never idle waiting on integration.
  They may run the **cheap, scope-limited `<CHECK>`** (e.g. `cargo check -p <touched-crate>`).
  When a change alters a public signature they **enumerate the dependents and name them
  in the report** — they do NOT build the expensive ones; rudolph verifies those once, in
  the warm canonical tree. They **never** run the full `<GATE>`/whole-project sweep in
  their own workspace: **each full build cold-populates that workspace's own multi-GB
  output tree, times N helpers in parallel, which fills the disk** (see the disk/artifact
  hard rule below). And they never touch the canonical checkout or each other's workspace.

If you remember one thing: **elves `<CHECK>` + push their branch; rudolph `<GATE>` +
merges; Santa orchestrates and touches nothing.**

---

## Rudolph — the integrator, always a tmux agent

**Always create one.** Never run the integrator as an orchestrator subagent: a subagent
reinitialises its context on every message, so the integration knowledge — which
branches are dangerous, which conflicts must not be resolved, what was already verified
— is rebuilt from scratch each time and burns tokens doing it. A tmux agent keeps it.

```bash
# Launch a SHELL first, then the agent inside it. Never `-- claude` directly.
tmux new-session -d -s rudolph -c <CANONICAL-CHECKOUT>
tmux send-keys -t rudolph 'claude --name "rudolph (integrator)"' Enter
```

**Spawn every tmux agent through a shell — this applies to elves too.** `tmux
new-session -- claude` starts the harness with **no shell in its path**, so it inherits
the **tmux server's** environment, which is as old as the server. A profile fix
(`~/.zshenv`) reaches every shell including non-interactive ones — and cannot reach a
process that never ran one.

The failure is nasty because it is invisible and misattributed: on one machine the tmux
server predated a build-cache change, so harness-spawned agents carried a
`RUSTC_WRAPPER` pointing at an uninstalled binary. Every push died inside the gate, and
the gate reported it as a *documentation* failure — sending the author to audit docs
that were never wrong. Shell-spawned lanes on the same host pushed fine, which made it
look session-specific rather than structural.

**To repair an already-mis-spawned agent without losing its context:** take its session
id from `~/.claude/projects/<project-dir>/<id>.jsonl` (newest mtime), kill the tmux
session, recreate it running the shell, then `claude --resume <id>` inside it. The
conversation is on disk; only the process is replaced. **Verify the fix directly** —
`echo $RUSTC_WRAPPER` (or whatever the variable was) in the new session, before
concluding it worked.

Brief it once as a **standing role**, not a task. The brief must carry:

- **The boundary**: it merges, elves never do; Santa never touches its checkout.
- **Verify by CONTENT, not ancestry.** A change can be an ancestor of the trunk with its
  content absent. Pair every claim with a **control that must come out different** — a
  marker present after the merge and absent on the pre-merge revision.
- **Route stderr separately from stdout.** An error's text is non-empty and reads as
  success. This single habit catches more than any other.
- **Know which outputs are impossible, not merely wrong** — an empty trunk ref, a subset
  larger than its total, a test count from a run you watched compile. When one appears,
  **suspect the instrument, never the repository.** Impossibility ends the argument;
  a wrong value only starts one about methodology.
- **Freeze BEFORE the integrator starts, not alongside it.** The handshake has a race:
  a lane told "keep working locally" while a verification is already running may have
  pushed seconds earlier, and the integrator then discards evidence gathered against a
  head that moved. Send the freeze first, confirm the lane acknowledged it, and only
  then hand the PR over. When it races anyway, say plainly that the timing was yours —
  the lane followed the instruction it had.
- **The freeze never blocks a fix.** A frozen lane still owes pushes that make its
  branch verifiable — a rebase, a conflict resolution, a finding the integrator raised.
  The freeze protects verification **in progress**, nothing else; if the branch cannot be
  verified until the lane pushes, unfreeze, let it push, refreeze. This collides on first
  contact otherwise, and the collision looks like the lane being obstinate.
- **Tell a lane to rebase EARLY, not at merge time.** A long-lived branch drifts behind
  trunk while it works, and the cost is not the conflict — it is that every number the
  lane measured (floors, counts, ledger figures) describes a tree that no longer exists,
  and every check it ran was against the old base. Merging such a branch can silently
  carry an old ceiling forward and re-permit retired debt. Watch the fork distance and
  say so while the lane is still working; rebasing at merge time means verifying twice.
- **Check mergeability BEFORE spending verification.** A conflicting branch cannot be
  verified at all, so a full contract run against it is wasted from the first command.
  And the freeze below does not apply to it — there is nothing to protect while it cannot
  be verified, and resolving the conflict *requires* the push the freeze forbids. Unfreeze,
  let the lane rebase, re-freeze when it reports clean, and re-capture the base: the
  pre-rebase revision is void, not stale.
- **A branch under verification is frozen — tell the lane, do not just hope.** A lane
  that pushes while the integrator is verifying its PR invalidates every result gathered
  so far, and the only remedy is to discard the work and re-run it. The lane is not doing
  anything wrong; nothing tells it the integrator started. Santa announces "your branch is
  under verification, hold" and "merged, push freely" as an explicit handshake. This is
  the cheapest of the three head-movement defences and it prevents the problem the other
  two only detect.
- **Pin the head in the merge call itself, not in a check before it.** Comparing the
  head and then merging leaves a window; passing the expected revision to the merge API
  (`gh api ... -f sha=<verified-head>`) makes the platform reject the merge if the branch
  moved. **Evidence is only valid against the revision it was gathered on**, and standing
  branches move during verification, not merely before it.
- **Never squash** — change IDs are the durable identifiers a ledger cites.
- **Stop rather than resolve** a conflict in any shared bookkeeping file (allow-lists,
  ledgers). Those have no mechanically obvious side: one arm restores retired entries,
  the other silently drops live ones, and both produce a plausible file.
- **Fix the mechanical, report the substantive — and know which is which.** The blanket
  rule "never fix, always report" is wrong in one direction: it bounces PRs for pure
  bookkeeping while lanes sit idle waiting on a round-trip that teaches nobody anything.
  That does not drain the queue, it moves the wait around.
  - **FIX IT YOURSELF, in place, then merge** — staleness caused by *trunk moving* rather
    than by the lane; a re-merge whose only conflicts are **generated artifacts**; a
    regenerated inventory, a fmt fix, a lockfile refresh. Anything deterministic where the
    lane's judgement is not involved. **Never resolve a generated file by taking a side or
    hand-editing it** — its content is a function of the tree that produced it, so any
    merged version is fabricated evidence that parses and validates. Regenerate, always.
    Say in the report what you fixed, so the record shows the merge carried
    integrator-authored bytes.
    - **The commonest instance is a stale candidate merge tree.** The forge recomputes
      `refs/pull/N/merge` only when the PR **branch** is pushed, never when trunk moves —
      so after every merge, every other open PR is stale, and the gate refuses to verify a
      tree the real merge will never produce. The fix is a push, not a lane round-trip:
      merge trunk into the PR branch (two parents, never a rebase), push, then merge the PR
      pinning the refreshed head. **Safe only while no lane is working that branch** — an
      integrator push lands underneath a lane mid-rebase, the same race that eats lanes'
      work. Confirm the lanes are idle, say so when authorizing it, and stop rather than
      resolve if the refresh merge itself conflicts.
  - **REPORT IT, do not fix** — a lint or gate rule the lane *violated*; a design or
    correctness finding; any judgement call the author is better placed to make; any shared
    bookkeeping file where both arms of a conflict look plausible (stop and ask Santa).
    **A fix by rudolph teaches nobody**: in one campaign the same lint was fixed by the
    integrator twice in an hour because the lane that produced it never saw the rule.
  - **The test between them:** *"would fixing this deprive someone of a lesson they need?"*
    If yes, report it. If it is bytes that went stale because the world moved, fix and merge.
  - When reporting, leave a PR comment with the rule name, the file:line, the verbatim gate
    output, and what would satisfy it; tell Santa; move to the next branch without blocking.
  - **Carry the measurements, AND tell the lane to re-measure.** A comment naming the
    exact numbers saves the author a re-derivation — but on a **standing branch the lane
    keeps pushing to**, those numbers have a shelf life and the lane will invalidate them
    before it reads the comment. Numbers without "re-measure before you act on this" turn
    precision into a trap: the author fixes to a figure that was true when you measured
    and is wrong when they land it.
- **Never baseline, never gate-skip, never override** without explicit per-instance
  authorization from Santa. What the fix/report split changes is only *who fixes* a
  finding, never *whether* it gets fixed.
- **Report BOTH outcomes** — merged and failed — to Santa and on the PR. Santa needs both
  to tell an improving lane from a repeating one.
- **Report after each merge, not per queue** — and **report absences too**. A prediction
  that fails is as informative as one that holds.

### Grant standing merge authority EARLY — Santa in the loop is the bottleneck

The integrator is already the serial constraint. An integrator that must also *ask* before
each decision is a serial constraint with a round-trip attached, and Santa becomes the
thing the queue waits on. This is the single most expensive mistake available to Santa, and
it is invisible while it happens: every individual approval looks like diligence.

**The tell is a question the integrator could have answered itself.** "Should I retry or
wait?", "regenerate or investigate first?", "drop this branch or hold?" — an integrator
asking those has all the information needed to decide and is blocked on ceremony. When you
see one, do not answer it. Grant the authority and say so.

**Grant it explicitly, as a standing list**, or it will not be used:

- regenerate ANY stale generated artifact the gate names (verify additive-only, commit, proceed)
- rebuild a collection, drop a branch from it, re-merge a lane's updated tip
- instruct lanes to rebase, fix, or push — the integrator speaks for Santa on that
- collect several mergeable PRs and gate once, without asking

**Escalate on exactly three things**, and say these are the only three:
1. a real correctness finding — not a lint, not a stale artifact
2. a regeneration whose diff REMOVES entries rather than adding them
3. a conflict in a shared bookkeeping file where both arms look plausible

"If you are unsure whether it qualifies, it probably does not — merge."

### Do NOT re-run verification the gate already runs

No pre-merge clippy, no pre-merge `check-merge`, no control runs "to be sure". **The merge
gate IS the verification**: if it passes, merge; if it fails, fix what it named and retry.
That loop is the whole job.

Re-verifying ahead of the gate feels careful and is not. It doubles the most expensive step
in the pipeline to re-learn something the next ten minutes would have told you — and on a
warm tree that is 20+ minutes per repetition, paid by every PR behind it.

**Where verification DOES belong is at the author's desk, before the push.** A lane running
the full local pre-merge recipe costs one compile in one workspace; the same failure found
at the integration boundary costs a merge-gate cycle plus a round-trip to the lane that
wrote it. Make that a standing pre-push requirement for lanes, and never hand-type the lint
flags — use the repo's own wrapper script, because a scoped lint run that omits
`--all-targets` reports clean on integration-test targets it never compiled.

## Elves — count and kind are the user's call

**Every elf brief points at [`elf-rules.md`](elf-rules.md)** (shipped next to this
file): draft PR at start, progress checklist, own workspace only, one build
configuration, targeted tests, one verification pass, and the gate's cheap steps
before ready. Repeat the pointer on every reassignment.

**How many elves and whether they are codex or claude is dynamic.** Ask or take the
user's stated preference; there is no fixed number. What is fixed is the shape:

- one isolated workspace each — **ONE, and they never create a second.** A lane that
  spawns `review-<pr>`, `<lane>-design`, or `<lane>-check` workspaces for side-work and
  leaves them behind is how a fleet goes from 6 workspaces to 61. Nearly nothing needs a
  second checkout: `jj file show -r <rev> <path>`, `jj diff -r <rev>`, and
  `git show <sha>:<path>` read any revision from where the lane already stands, and
  reviewing a PR is reading a diff. Where one is genuinely unavoidable — an actual build
  against a foreign head — it is `jj workspace forget`-ed and its directory removed the
  moment it is done. Each carries its own multi-GB `target/`; that is the whole cost.
  **Put this in the INITIAL brief, not as a later correction** — a lane told afterwards
  has already left three behind.
- **a long-lived branch per phase**, not per task — each step is the base for the next,
  and re-deriving it is how a serial lane or a multi-step migration stalls
- before every step: fetch, rebase onto trunk, and **abandon changes that have become
  empty** — an empty change post-rebase is work that landed, not work lost
- after a step: push the branch, open or update the PR, **and immediately continue**

**No invisible work, ever. A long-running lane pushes at least every 30 minutes, to a
draft PR that carries its name.** This is what lets the user and Santa read fleet state
from the PR list alone, instead of asking or inspecting workspaces.

- **Every branch a lane touches has an open DRAFT PR from the start.** Its title is
  prefixed `[<lane-name>]`, e.g. `[elf3] ACT.10: …`. A branch with no PR is invisible work.
- **Push every finished commit at least every 30 minutes**, red proofs included, using the
  repo's sanctioned gate skip for WIP pushes. The full gate still runs on the final push
  and on merge.
- **The PR's draft state is the hand-off signal.**
  - Draft = the owning lane is working on it. Nobody else touches it, and the verifier
    and merger skip it.
  - Ready = the lane is done; the pre-gate verifier and then the merger take it.
  - The lane flips it back to draft the moment it changes the PR again, including when
    it fixes a bounced finding.
  - A verifier that bounces a finding flips the PR back to draft too.
  - The verifier and merger act only on non-draft PRs, at the head they verified.
- **The PR description is a STATUS CHECKLIST, not prose.** Every item of the lane gets one
  line, done or open (`- [x]` / `- [ ]`). The lane replaces WIP paragraphs with it and keeps
  it current: tick items with the 30-minute push, and only when an item actually changed
  state since the last tick. Never touch the description or a checkbox when nothing changed.
  Anyone can then read a PR's state at a glance without asking the lane or reading its pane.
  - **Tick with `santaing/pr-tick.sh <pr> "<item text>"`** (`--undo` to untick). GitHub has
    no per-checkbox API, and even the web UI rewrites the whole body on a click. The script
    does that round trip, so a tick costs the lane one short command instead of reading and
    re-writing its description. A vague match that hits zero or several lines is refused.
- **The `[<lane-name>]` prefix means ownership until merge.** The lane keeps the PR while
  the verifier checks it, and while it waits parked on a dependency.
  - Only when the lane truly leaves the PR for good, retitle it `[unowned] …` and add an
    `unowned` label.
  - The PR list then answers "who has this?" and "what needs an owner?" on its own.
- **Speed mode (OPT-IN, OFF by default; only when the user switches it on):** lanes run no
  cargo at all (no test, check, clippy or build). They write code, push, and mark the PR ready.
  The integrator compiles, tests and gates in its warm checkout and bounces the exact errors
  back. Normally lanes run their own scoped checks.
- **Full-workspace sweeps run ONCE, at the end of a lane.** While prerequisite PRs are still
  open, a lane runs scoped checks only (touched crates, focused tests). It never re-runs
  workspace-wide checks that it already knows fail on another PR's work: each run burns
  wallclock and slows every other lane and the merge gate.
- **A big lane splits its serial, mechanical work out for freed lanes**, in batches, as
  "Split-off candidates" in its PR, so other lanes code those batches in parallel while it
  keeps the work only it can do.
- **A lane STAYS ON ITS LANE UNTIL ITS WORK IS MERGED. One active PR per lane.** A lane
  whose PR is ready but not yet merged is NOT free. It holds the PR, fixes whatever the
  verifier bounces, and gets its next scope only once the PR MERGES.
  - The reason is tokens. A lane that switches to new scope and is then pulled back to
    fix its old PR pays to rebuild both contexts every time it switches.
  - Briefing new scope early also leaves two half-owned PRs. Santa enforces this; the
    lane cannot.
- **Put this in the INITIAL brief**, and repeat it on every reassignment. Without it,
  lanes accumulate hours of local-only commits that only a workspace inspection reveals.

**Give each long-running phase a PERMANENT lane.** A phase that keeps getting picked up
and put down is re-derived every time; a permanent lane keeps the map in its head. Where
phases build on each other, this matters twice over:

- **Their work lands on trunk continuously, not at phase completion.** Rudolph merges
  what is ready as it is ready, even while the phase has work left.
- **Each rebases onto trunk at the start of every WP or substep**, so it picks up the
  others' landed work instead of diverging from it.
- Expect several phase PRs open and **growing** at once. Rudolph re-reads each head
  immediately before merging — the change-ID list it inspected may be short by then.

**When a lane's PR fails the gate, the LANE fixes it, not rudolph.** That is what makes
the permanent-lane arrangement compound: the author sees the rule and stops reproducing
it, instead of an integrator silently absorbing the same finding repeatedly.

**Re-arm the watcher whenever the fleet changes, and check what it actually counts.**
Replacing an agent, adding a lane, or losing one to a quota limit leaves the monitor
watching the old set. A watcher that counts *sessions* rather than *work* reports full
health while pointed at dead panes — a killed agent's tmux session still exists, so
"N/N alive" stays true while the lanes that replaced it are unwatched. Restate the
session list on every fleet change, and confirm the names you passed are the names
that are working.

**Watch for silent model changes and memory pressure — both look like healthy work.**
A tmux agent can fall back to a smaller model mid-run; the footer is the only place it
shows. An integrator on a 200k window carrying 400k of context keeps reasoning fluently
while dropping the verification history it is merging on. Check the model line, not the
output quality. Fix with `/model`, choosing the large-context variant explicitly — the
bare model name may select a smaller window.

**Size the fleet to the INTEGRATOR's throughput, not to the number of slices.**
One integrator verifying thoroughly is the serial constraint. Lanes that outproduce it
do not ship sooner — they queue, while contending for the same shared build cache and
slowing every lane including the integrator's own. If the queue keeps growing, park
lanes that already have a PR in it. Three lanes that merge beat five that wait.

**N lanes compiling at once is over-subscription, and the machine says so before you do.**
Watch swap, not just liveness. When it thrashes, park lanes rather than capping the
build's job count — the repo's `jobs` value is checked in and stands. Park the lanes
whose output is *already queued for merge*: more branches from them cannot help while
the integrator is the constraint. Tell a parked lane a kill by `signal: 9` is the
machine, not its branch, or it will diagnose a defect that is not there.

**Releasing a parked lane takes `/goal resume`, not a message.** An interrupted goal
shows `Goal stalled` and a plain instruction leaves it stalled — it acknowledges and
does nothing.

**A PR comment does not reach a lane. Santa relays every finding into the pane.**
A tmux lane reads its pane; nothing makes it poll GitHub. So a finding left only as a PR
comment lands where the one agent who must act on it never looks — and the failure is
silent in the worst way: the comment exists, it is correct, it is even courteous, and
the work simply never happens.

- **Rudolph reports each finding to Santa AND comments on the PR.** The comment is the
  durable record for humans and for the next integrator; the relay is what actually
  changes the code.
- **Santa relays it into the lane's pane**, in full — file, exact edit, and why no gate
  caught it. Do not summarise it to "see the PR comment".
- **The tell is repetition without motion:** the same finding commented twice and pushes
  landing in between that do not touch the named file. Read that as *not delivered*,
  not as *deprioritised*. Instruct rudolph to escalate rather than comment a third time —
  a third comment is the protocol failing louder, not working.
- **Numbers in a comment go stale on a standing branch.** Whenever a finding carries
  measured values, the relay must say **re-derive at the moment of commit, never copy
  the figure** — the lane's own progress is what invalidates it.

---

## Roles and topology

```
                ┌─────────────────────────────────────────┐
                │  SANTA  (you, the orchestrator)          │
                │  • owns the canonical checkout           │
                │  • owns <TARGET> branch + all pushes     │
                │  • runs the full <GATE>, fixes, merges   │
                │  • briefs, goals, monitors, integrates   │
                └───────┬───────────────┬───────────────┬──┘
                        │               │               │
            brief+goal  │   brief+goal  │   brief+goal  │   (temp-file protocol)
                        ▼               ▼               ▼
                 ┌───────────┐   ┌───────────┐   ┌───────────┐
                 │ helper A  │   │ helper B  │   │ helper C  │   (dynamic count)
                 │ codex/... │   │ codex/... │   │ codex/... │
                 │ own wkspc │   │ own wkspc │   │ own wkspc │
                 │  <CHECK>  │   │  <CHECK>  │   │  <CHECK>  │
                 └─────┬─────┘   └─────┬─────┘   └─────┬─────┘
                       │ .done         │ .done         │ .done
                       └───────────────┴───────────────┘
                          Santa collects, integrates onto <TARGET>,
                          runs <GATE>, pushes.
```

- **Dynamic number of helpers.** Use as many as the work parallelizes into and no
  more. You do **not** have to keep every helper busy at once — schedule them: a
  helper that finishes picks up the next independent slice. Idle helpers are fine;
  over-subscribing dependent work is not.
- **Santa may also run a helper** on its own checkout if that's convenient — but keep
  the roles straight: when you're acting as Santa you push/gate; a helper never does.
- **Isolation is mandatory.** Every helper works in its **own** `<WORKSPACE-NEW>`
  checkout so concurrent edits never collide. In a colocated `<VCS>` (e.g. `jj`), use
  the VCS's workspace mechanism, **not** a shared-HEAD `git checkout`/`git worktree`,
  which would yank sibling workspaces onto the same branch.

---

## Dependency-aware workspace planning (do this before fanning out)

Parallel work is only safe when the slices are independent. Before you spawn helpers:

1. **Map the dependency graph of the work.** Which slices are independent? Which
   depend on another slice's output? (E.g. WP-2 and WP-3 build on WP-1's new module.)
2. **Base each helper's workspace correctly.**
   - Independent slices → each helper's workspace off the **current `<TARGET>` tip**.
   - A dependent slice → either base its workspace off the **parent slice's** change
     (so it sees that code) and accept the serialization, or give it its **own fresh
     workspace off `<TARGET>`** and have Santa integrate the parent first, then rebase.
   Decide deliberately and write it down; don't let a hidden dependency turn into a
   merge conflict you discover at integration time.
3. **Rebase `<TARGET>` onto the latest mainline FIRST**, before creating helper
   workspaces, so everyone branches from current reality.

> This is the **composable-not-hierarchical** gate applied to *work scheduling*: name
> the real dependency web among the slices before you flatten it into a parallel
> fan-out; a slice you wrongly treated as independent is a dropped edge that returns
> as a conflict.

---

## The lifecycle

### 0. Prep (Santa, once)

- Update the canonical checkout; **rebase `<TARGET>` onto latest mainline**.
- Map the work into slices + their dependency graph (above).
- Decide how many helpers and which slice each starts on.
- Ensure helpers exist (BREED-CODEX / BREED-CLAUDE) — one tmux session each, each in
  its own `<WORKSPACE-NEW>`.

### 1. Initialize each helper (fresh context)

A freshly-spawned or reused helper is **dumb about the project** until told otherwise.
For **brand-new** work, give it a clean slate first (**REINIT**: `/clear`, or
exit+relaunch codex in its window — you can also just close the tmux session and breed
a new one; whichever is cleaner).

Then hand it an **initialization brief via the temp-file protocol** (never the
cmdline — special characters and hook-trigger strings mangle or block):

- Have it read the project's `README`, `AGENTS.md`/`CLAUDE.md`, contributing +
  implementation/house-rules docs, and skim recent history, so it relearns how the
  repo works.
- Give it its **slice**: exactly what to build, the acceptance criteria, and the
  guardrails — **work only in your assigned workspace `<DIR>`; drive everything through
  `<VCS>`; you may run `<CHECK>` but NOT the full gate; you do NOT push and you do NOT
  merge; write the done-file when complete.**
- End with *"Work through THIS message first and confirm you understand before doing
  anything; do not modify or inspect any workspace yet."*
- **Wait for the helper to go idle and read back its acknowledgement** before setting
  its goal. A helper that misread the brief will happily do the wrong thing for an
  hour.

### 2. Set the goal (autonomous run)

Once acknowledged, set the helper's **`/goal`** (GOAL op) so it runs to completion
autonomously. The goal must restate the terminal done-condition and the guardrails,
and must include **writing the unique `.done` file** on completion (DONE-FILE op).

### 3. Monitor — an EDGE-TRIGGERED watcher, not a done-file

**A `.done` file encodes exactly ONE state: "finished AND remembered to write it".**
It is structurally silent on every real failure mode:

- blocked on a dialog waiting for a keypress (update prompt, hook-trust prompt,
  "retry with a faster model" — each blocks *forever* and says nothing);
- went idle without writing a report (quit early, goal silently paused);
- the tmux session died;
- still "working" but thrashing the machine.

Those are the failures that actually cost hours, and a done-file cannot express any
of them — it just never appears, so **"not there yet" looks identical to "dead 40
minutes ago."**

> **NEVER hand-roll `until [ -f <done> ]; do sleep …; done`.** That loop is
> *exactly* the blindness this whole section exists to remove: it can only ever fire
> on the one happy state and is structurally silent on a helper that blocked, paused
> to ask you a question, quit early, or died — so you sit waiting on a corpse. Reading
> this section and then writing that loop anyway (it has happened) defeats the point.
> The reflex when you want to "wait for the helper" is to **arm `watch-elves.sh`**,
> not to write a sleep-loop on the done-file.

**Arm the persistent watcher instead** (`watch-elves.sh`, shipped next to this file),
run through the `Monitor` tool so each stdout line becomes one event:

```bash
<skill-dir>/watch-elves.sh <report-dir> codex codex2 codex3 rudolph
```

For operation-store monitoring, set `WATCH_JJ_REPOS` to newline-separated repo paths and
`WATCH_JJ_MAINTENANCE_TOOL` to the Foundlings `tools/scripts/jj_op_maintenance.py` path.
The watcher checks hourly and alerts on stores over 5 GiB. With `WATCH_STAY=1`, it runs
the daily prune and trim only after every watched session is terminal for two passes; include
every repo writer in the watched sessions.

**For a long campaign, arm `supervise-elves.sh` instead** (shipped next to this
file); it wraps the watcher and closes the one gap the watcher cannot close for
itself:

```bash
HB_EVERY=600 <skill-dir>/supervise-elves.sh <report-dir> codex codex2 codex3 rudolph
```

Edge-triggering is what keeps `watch-elves.sh` from becoming the context problem
it exists to solve — but it also means **a healthy quiet watcher and a dead one
emit exactly the same thing: nothing.** Silence is not evidence that the fleet is
fine. The supervisor adds three things: a `HEARTBEAT` on a fixed cadence (so
silence past ~2 beats is *diagnostic*), an append-only log so events survive the
harness task dying and can be read back afterwards, and auto-restart if the
watcher exits — with the restart emitted as its own event. Verify the monitor is
alive before you end a turn, not merely that you started one; the harness-side
task can die while the shell process lingers, so a process count is not proof.
The log is.

**Two modes keep the monitor from waking the orchestrator for nothing**
(auto-resume is ON by default, quiet heartbeats are opt-in; every stdout line is a turn):

- `WATCH_AUTORESUME` (default `1`; `0` opts out) — a lane whose pane shows both `Goal stalled` and
  `Selected model is at capacity` is resumed (`/goal resume`) by the watcher itself,
  at most once per `WATCH_RESUME_GAP` (180 s), logged to
  `$WATCH_RESUME_LOG` (default `<report-dir>/auto-resume.log`), and **not emitted**.
  It speaks only as `STUCK <lane>` when `WATCH_RESUME_MAX` (12) resumes in a row did
  not get the lane working again. Any other stall still surfaces as `IDLE`. It never
  switches models.
- `HB_QUIET=1` (supervisor) — heartbeats go to the log, not stdout. Read liveness
  from the log: no `HEARTBEAT` line newer than ~2 x `HB_EVERY` means it is dead.

```bash
HB_QUIET=1 HB_EVERY=600 <skill-dir>/supervise-elves.sh <report-dir> codex codex2
```

Test: `tests/autoresume.sh` (both directions, fake `tmux`, nothing real touched).

It emits seven signals, and **only on a state transition**:

| Event | Trigger | Your response |
|---|---|---|
| `REPORT-READY` | report file appears (+ line count + first 300 chars) | verify → integrate → gate → push |
| `DIALOG` | pane matches an update / trust / allow / retry prompt | send the keypress |
| `WORKING` | pane shows a tool call in flight | nothing — it's healthy |
| `IDLE-STALL` | N idle ticks, **no** report | re-nudge; it quit early **or is waiting on you** — read the pane: a helper that stopped to surface a genuine blocker (a move-map conflict, a missing decision) shows up here too, and the right response is to answer it + resume its goal, not just poke it |
| `IDLE-DONE` | idle **with** a report | collect and integrate |
| `DEAD` | `tmux has-session` fails | re-breed that helper |
| `DISK`/`MEM` | `< 60G` free, or `> 4G` swapped | stagger the builds, reclaim a workspace |

**Four design rules that make it work — keep them if you rewrite it:**

- **Edge-triggered, never level-triggered.** It stores prior state per helper and
  speaks only on a transition, so a helper working 40 minutes produces exactly ONE
  `WORKING` line, not 40. Otherwise monitoring itself floods your context — which is
  the very problem monitoring was supposed to solve.
- **NEVER diagnose a wedge from outside the pane. READ THE PANE.** An integrator running a
  long gate is indistinguishable, from the process table, from one that has died: no child
  processes it owns are recognisable, its context counter is frozen because it is *waiting*
  rather than thinking, and trunk has not moved because nothing has merged yet. Every signal
  says "stuck". The pane says `Regenerating <artifact> via the full oracle write (~13 min,
  known slow). Waiting.` — which no amount of `ps` would have told you.
  - **The three-signal test is NOT sufficient on its own.** "No process, frozen counter,
    unchanged trunk" is the correct *screen*, but it is satisfied by a slow gate as readily
    as by a corpse. Treat it as a reason to read the pane, never as a conclusion.
  - **The cost of guessing wrong is asymmetric.** A wedge left alone for one more poll costs
    minutes. Interrupting a live gate throws away a full candidate-tree build — the most
    expensive single operation the fleet performs — and the integrator has to start over.
    So when the two readings are consistent with the same evidence, assume the gate is alive.
  - **Do not "nudge" an integrator you have not read.** Queued nudges pile up in its input
    and it processes them all when the gate returns, which looks like the wedge you feared.

- **`IDLE-STALL` vs `IDLE-DONE` is the whole trick.** Same observable condition (the
  pane stopped moving); the presence of the report file disambiguates *finished* from
  *gave up*. This is precisely the distinction a bare `.done` file cannot make, and
  "helper went idle with gates red" is the single most common way a fleet silently
  stops making progress.
- **Debounce idle by 2 ticks.** Codex briefly stops printing between tool calls; a
  1-tick trigger cries wolf constantly.
- **Guard the machine, not just the fleet.** N concurrent Rust builds is exactly the
  shape that fills a disk. The resource check wakes you *before* the machine dies
  instead of after.

**Portability:** state lives in files, not `declare -A` — macOS ships bash 3.2, which
has no associative arrays. (Learned the hard way: the first version died instantly on
`declare: -A: invalid option`.) A restarted watcher therefore resumes with its
edge-detection intact instead of re-announcing everything.

**After unsticking, re-confirm the helper is back ON its goal.** Answering a prompt or
clearing a menu frequently leaves an autonomous agent **paused, not resumed** — a
codex drops to `Goal paused (/goal resume)` and then sits idle forever. Every unstick
ends with: capture the footer, and if it is not actively pursuing, resume/re-set the
goal. An unstuck helper that isn't pursuing its goal is still effectively stuck — it
just looks calm. (The watcher will tell you: it reappears as `IDLE-STALL`.)

**Arm it at dispatch time, not later.** "No watcher armed" is a real failure the user
will feel as silence.

**It disarms itself — and that is deliberate.** Once every watched helper is terminal
(`IDLE-DONE` or `DEAD`) for two consecutive passes, it emits `FLEET-COMPLETE` and
exits. `IDLE-STALL` is NOT terminal: a stalled helper needs a nudge, not abandonment,
so the watch stays armed. Pass `WATCH_STAY=1` when you intend to reassign helpers and
want one watcher across the whole session.

Why this is built in rather than left to the orchestrator: an edge-triggered watcher
with nothing left to report is **indistinguishable from one that is not running**. A
forgotten watcher therefore polls a finished fleet indefinitely and stays silent about
it — which is exactly how this was found (a watcher ran ~2.5 hours against an elf whose
work had already been integrated). "Remember to stop it" is not a control when the
failure mode is silence.

### 4. Collect + integrate (Santa)

When a helper signals done:

1. Read its `.done` (branch/change id + its `<CHECK>` status), then **delete the
   done-file** so the next assignment starts clean.
2. **Pull its change into `<TARGET>`** from its workspace (VCS-appropriate: fetch the
   change / cherry-pick / merge the workspace's commit). Do the integration work on the
   canonical checkout you own — helpers never do it.
3. **Resolve conflicts** and reconcile against anything you've already integrated.
4. **Run the full `<GATE>`** on `<TARGET>`. Fix whatever it flags — *this is Santa's
   job, not the helper's.* (You may hand a well-scoped fix back to a helper, but the
   gate itself runs on your checkout.)
5. **Merge to `<TARGET>`.** Only rudolph merges — never squash; change IDs are the durable identifiers a ledger cites.

### 5. Reassign or wind down

**Wind-down is a step, not an afterthought.** When the objective is done: confirm the
watcher has disarmed (`FLEET-COMPLETE`, or stop it explicitly if you passed
`WATCH_STAY=1`), delete the report files so a stale one cannot read as "finished" for
the next assignment, and reclaim each helper's workspace and its multi-GB output tree.
A fleet that is "done" but still holding watchers, reports, and workspaces is not done.


- A finished helper gets its **next independent slice** (REINIT for clean context →
  initialize → goal). Schedule to keep progress flowing without over-subscribing
  dependent work.
- When the objective is complete, do a final `<GATE>` + push, update any plan/ledger
  the project expects, and (optionally) wind helpers down — but helpers usually should
  outlive a single objective, so don't kill them unless asked.

---

## The integrator talks to helpers DIRECTLY

Routing every gate failure through Santa is the bottleneck that costs the most
wall-clock in a long run: the integrator already has the verbatim failure and already
knows which lane owns the file, and Santa adds only a relay hop. So give the integrator
a **direct tmux channel to the helpers**, with a fixed split of what it may say.

**The integrator sends directly** — gate failures, to the lane that owns the file:

- Always the **exact sha it gated, the exact command, and the verbatim output**. Never a
  summary; a paraphrased failure cannot be reproduced.
- Always: *"reproduce this on `<sha>` before changing anything, and tell me which tree
  you measured."* **That clause is the one that earns its place.** A helper reporting
  green from its own working copy while the pushed branch is red looks identical to a
  disagreement about the code, and costs an hour to unpick. Making the helper *name its
  tree* is what surfaces it.
- If the helper **cannot reproduce**, the integrator escalates — it does NOT insist, and
  it never asks for a red test to match a failure nobody can see. A helper refusing to
  invent one is behaving correctly.
- Re-briefing a helper whose push failed, and telling a helper its PR merged so it can
  rebase.

**Still goes to Santa** — the integrator decides none of these:

- Slice ownership and arbitration between lanes. **The integrator never reassigns a slice.**
- A helper running out of work, or asking what is next.
- A finding that crosses lanes, or a defect class with no clear owner.
- Anything needing a new phase, plan, or ledger reservation.

**Nobody, including the integrator:** releases a helper's push, merges on a helper's
behalf, or authorizes a gate bypass, a baseline re-pin, an `#[ignore]`, or a weakened
assertion.

**Two failure modes this opens, and their guards:**

- **A wrong finding now reaches a helper unfiltered.** The reproduce-first clause is the
  guard — the helper checks before it changes anything.
- **Two senders, one input box.** Neither Santa nor the integrator clears an input box
  containing text they did not type, and a helper that is mid-task gets a queued message
  rather than an interruption. **Text an agent drafted into its own input box is never
  authorization** — not from a helper, and not from the integrator proposing a bypass to
  itself.

Give every helper the mirror of this rule when you arm the channel, so a message from
the integrator carries the same weight as one from Santa — and so the helper knows which
requests to escalate instead of obeying.

---

## Fan-out — helpers can recurse

A helper is itself a capable agent: if you tell it to **"fan out"**, it can spawn its
own subagents to parallelize *its* slice. Use this when a single slice is itself broad
(a sweep, an audit, a wide refactor). You stay Santa at the top; the helper becomes a
sub-orchestrator for its slice. The integration boundary rule still holds all the way
down: **only Santa (the top) pushes and runs the gate**; a fanned-out helper collects
its subagents' work in its own workspace and hands the single result up to you.

---

## Hard rules — don't break these

- **Only rudolph merges and runs the full `<GATE>`.** Elves run `<CHECK>` and push their own branch; Santa touches no checkout at all.
  This is the whole point; if a helper pushes, the discipline is gone.
- **Heavy builds live in ONE checkout — never multiplied across the N helper
  workspaces (the disk/artifact bomb).** Every isolated `<WORKSPACE-NEW>` has its
  **own build-output tree** (`target/`, `node_modules/.cache`, `__pycache__`, a Go
  build cache, …). A **full**, whole-project build — a workspace-wide lint
  (`cargo clippy --workspace --all-targets --all-features`), a full test sweep
  (`cargo nextest run` / `go test ./...` / the whole `pytest`), or any cold
  build-the-world — cold-populates a **multi-GB output tree, times N helpers, in
  parallel**. That slows every machine to a crawl and can **fill the disk to the
  point the whole run dies**. So:
  - **Helpers run ONLY the cheap, scope-limited `<CHECK>`** in their workspace
    (`cargo check -p <touched-crate>`, `cargo test -p <touched-crate>`, a named
    `cargo nextest run -E 'test(x)'`, `tsc --noEmit` on the touched project).
    **FORBIDDEN in a helper workspace, with no exception worth the disk:**
    `--all-features`, `--all-targets`, the two together, `clippy` carrying either,
    `--workspace`, a full `nextest`/`go test ./...`/`pytest` sweep, and **`-p
    <composition-crate>`** — a crate that depends on everything (a kernel, a boot
    or wiring crate, the composition root) is a whole-workspace build wearing a
    `-p` costume, and its `--all-features` graph is the entire tree.
  - **A REGENERATION VERB IS A BUILD-THE-WORLD IN DISGUISE — it belongs to
    rudolph, not a helper.** The forbidden list above is written in terms of
    *flags* (`--workspace`, `--all-features`), so a project's own task verbs slip
    past it: they read as scoped tooling, not sweeps. Measured: an oracle
    regeneration verb compiled ~140 packages via `cargo test --no-run`; the
    artifact-staleness checker and the dependency-ledger writer were the same
    class. Two helpers running one concurrently put the machine at 40 compiler
    processes and **starved the integrator's own gate — the one thing actually on
    the critical path.**
    - **The reason it is rudolph's is NOT that regenerating is merge work.** It
      plainly is not. It is that **rudolph owns the one warm checkout**: its
      build-output tree is already populated, so the same regeneration there is
      incremental rather than cold, and it happens once instead of times-N.
    - **The tell, since flags will not save you:** ask what the verb *compiles*,
      not what it is named. Anything that builds the test graph, the whole
      workspace, or a composition root to produce its output is heavy however
      narrow its name looks.
    - **So a helper that hits a stale generated artifact REPORTS it and holds.**
      Santa routes the regeneration to rudolph, or clears exactly one helper to
      run it while rudolph is idle. A helper must never start one because a gate
      refusal implied it.

  - **This rule is broken by a SECOND, well-meant instruction — check every brief
    against it.** Measured: after a helper shipped an API change that broke a
    dependent crate, the orchestrator added "check every direct dependent" to the
    briefs. Correct instinct, ruinous mechanics — the dependent WAS the
    composition crate, so four helpers each cold-built the world in their own
    `target/`, and thirteen workspaces reached 60 GB. The orchestrator had quoted
    this very rule at them in the same brief.
  - **A MEASUREMENT brief is the same trap in a different costume.** "Establish the
    current red set", "re-measure the failing population", "find out what's broken
    now" all read to a helper as *run the whole suite*, because that is the only
    honest way to answer them. Measured: two helpers each ran a full
    `nextest --profile ci --no-fail-fast` in cold workspaces at the same time —
    ~22k tests, the world compiled twice — while the orchestrator had told them in
    the same session never to run a full sweep. Neither disobeyed; the brief asked
    for something only a full sweep produces.
  - **Whole-suite MEASUREMENT is the integrator's job, exactly like whole-project
    verification.** When a phase's subject IS the suite (a "main is red" phase, a
    post-rename sweep), rudolph runs ONE sweep in the warm canonical checkout and
    hands back the failing set **grouped by crate**; helpers then repair scoped,
    crate by crate. Never N helpers each deriving the same red set. Ask for the
    grouping and for which recorded failures are already fixed versus newly
    appeared — a single number hides the change and is what sends someone
    re-running the sweep.
  - **THE TELL YOU HAVE ALREADY BROKEN THIS: you are tuning capacity thresholds
    for helpers.** Scoped checks do not thrash a machine. If you find yourself
    setting memory or process limits, parking lanes for capacity, and recalibrating
    when the limits misfire, stop and audit what the helpers are actually RUNNING
    (`tmux capture-pane` and read the command, do not trust the brief). Measured:
    four threshold revisions, five park/stop cycles and an hour of orchestrator
    attention, all spent managing the symptom of two full sweeps that should never
    have been briefed. The thresholds were compensation for a scope violation, and
    every one of them eventually blocked a helper whose machine was idle.
  - **So verify dependents like this instead — report, then build ONCE.** The
    helper enumerates them (`cargo metadata` gives a real census, not a guess),
    checks only the ones that are genuinely cheap leaves, and **names the rest in
    its done-file**. Santa builds those in the canonical warm tree — which costs
    nothing extra, because the gate already compiles the world at push time. The
    check moves to where the build already happens.  
  - **The full `<GATE>` and any whole-project verification/closeout run once,
    SEQUENTIALLY, in the single canonical checkout** — one **warm** output tree
    reused across every slice, not N cold ones. Finish one slice's gate+merge, then
    the next; don't fan the heavy builds back out.
  - If the closeout must itself be driven by an agent, point **one dedicated
    closeout helper at the canonical checkout** (not at each slice's own workspace),
    so the heavy builds still hit a single output tree while the original helpers
    stay parked in their workspaces.
  - **Reclaim each helper's workspace IN THE SAME STEP as its merge** (drop the
    workspace + its output tree; e.g. `jj workspace forget <name>` + remove the
    dir). Not "at the end of the round" — the end of a round is when the next
    round starts, and a dead workspace is indistinguishable from a live one at a
    glance. Measured: twelve merged slices sat un-reclaimed at 54 GB while a
    thirteenth was still building. Tie it to the ledger update so it cannot be
    forgotten: merge, ledger, reclaim. Watch free disk across the run; if it drops
    toward a danger threshold, stop and reclaim before continuing.
- **Every helper works in its own isolated `<WORKSPACE-NEW>`.** Never two agents in one
  checkout. In a colocated `<VCS>`, use its workspace mechanism, never a shared-HEAD
  worktree/checkout that would drag siblings onto another branch.
- **Rebase `<TARGET>` onto mainline before fanning out**, and integrate onto `<TARGET>`
  — never let helpers target mainline directly.
- **An assignment is a GOAL, not a message: use `set-elf-goal.sh <session> <brief-file>`.** A
  plain message never changes a Codex elf's `/goal`, so it keeps pursuing the old one and falls
  back to it every turn; a `/goal ...` longer than talk-to-elf's inline limit is sent as a file
  pointer and never runs as a command. The script sends a short real `/goal` that points at the
  brief file, presses Enter on the "Replace goal?" menu only when that menu's objective names the
  brief, and exits 0 only once the footer shows a fresh "Pursuing goal" naming the brief (else
  exit 1 with the last footer). Put the full assignment in the brief file; keep the path short.
- **Send with `talk-to-elf.sh`, never a bare `send-keys`.** Write the brief with a file
  tool, then `talk-to-elf.sh <session> <file>`. It refuses to submit anything it has not
  read back off the pane, so a send either lands whole or fails loudly.

  **`tmux send-keys -l` loses the FIRST few characters, not the tail.** The Claude TUI
  routes typed keystrokes through a command/completion picker that eats them. Observed
  live: `Read /tmp/reply.md -- full brief...` arrived as `d /tmp/reply.md -- full
  brief...`. This is why "write it to a file and send a short pointer" is **not** a fix on
  its own — the pointer truncates too, and a mangled one-liner is harder to notice than a
  mangled brief. Three briefs were corrupted before an agent thought to mention it.

  What the script does, each part earned by a distinct failure:
  - **Bracketed paste** (`load-buffer` + `paste-buffer -p`) instead of `send-keys -l`. The
    TUI treats it as paste data and does not route it through the picker.
  - **Waits for the pane to be idle** first. Keystrokes sent into a working pane collide
    with the agent's own self-driving input and are silently cleared or misrouted.
  - **Reads the pane back and presses Enter only on an exact match** — comparing with all
    whitespace stripped, because `capture-pane` hard-wraps at pane width, so a whole-line
    `grep -F` can never match even on correct text.
  - **Refuses rather than retrying forever.** A fragment is not self-evidently a fragment:
    it reads as a complete instruction, carries no marker, and looks fine from the sending
    side. Failing loudly is the entire point.

  Anything over the safe paste length is left in the file and only a short fixed-length
  pointer is typed — a pointer that does not fit cannot exist. It also avoids special-char
  mangling and host-hook trigger strings, which the old temp-file protocol was for.

  **This does not generalize for free.** It is calibrated to the Claude TUI; codex panes
  may consume keystrokes differently. The guarantee it actually provides is narrower and
  more useful than "sends always work": you can no longer *believe* you sent something you
  did not.
- **Wait for acknowledgement before setting a goal.** Confirm the helper understood the
  brief; only then `/goal`.
- **Keep every active helper on a LIVE goal — this is how they keep working.**
  Autonomous helpers (codex especially — it's lazy) only keep grinding while a goal is
  active; a plain message will NOT sustain a long run, and a goal silently **pauses**
  after any interruption. So: after the brief is acknowledged → set the goal; after any
  unstick/answer/correction → re-confirm it's `Pursuing goal` and resume if paused. A
  helper off its goal produces nothing and never writes its done-file — it's silently
  idle, not working.
- **Unique, cleaned-up report files.** Mint fresh (or delete stale first); delete on
  collect. A leftover report is a false "finished" — and it will also make the watcher
  call a fresh assignment `IDLE-DONE` the moment it pauses.
- **Arm the watcher at dispatch time.** A fleet running with no watcher is a fleet you
  will discover is dead 40 minutes late. The report file alone cannot tell you.
- **Map dependencies before parallelizing.** An unnoticed dependency edge becomes a
  merge conflict. Base dependent slices deliberately.
- **Don't over-subscribe or busy-wait.** Idle helpers are fine; scheduling dependent
  work in parallel is not. Never hand-poll `capture-pane` in a loop — arm the
  edge-triggered watcher (step 3) and let it wake you.
- **Reinit for new work.** Old context bleeds into new slices — `/clear` or
  exit+relaunch (or close+re-breed the session) before a brand-new assignment.
- **Intent over wording.** These recipes are defaults; adapt the choreography to the
  actual task. If a step doesn't fit the work in front of you, do the thing the pattern
  is *for* (parallelize safely, keep the integration boundary, ship verified work),
  not the literal step.

---

## Pattern in chat

When the user says *"go santaing"* / *"drive the fleet on <plan/branch>"* / *"fan the
helpers out on X"* / *"orchestrate the codexes to build Y"*:

1. **Prep** — rebase `<TARGET>` onto mainline; map the work into slices + dependencies;
   decide helper count and starting slices.
2. **Ensure helpers** — spawn/reuse one tmux agent per active slice, each in its own
   `<WORKSPACE-NEW>` (breed-codex / breed-claude).
3. **Initialize each** — reinit for clean context; temp-file brief (read repo docs +
   the slice + guardrails); wait for acknowledgement.
4. **Goal each** — set `/goal` with the terminal done-condition + the `.done` file.
5. **Monitor** — arm `watch-elves.sh` via `Monitor` at dispatch; act on its events
   (`DIALOG` → keypress, `IDLE-STALL` → re-nudge, `DEAD` → re-breed, `DISK` → reclaim).
6. **Integrate** — on each done: pull the change onto `<TARGET>`, resolve, run `<GATE>`,
   fix, **push** (Santa only).
7. **Reassign** — hand finished helpers the next independent slice; repeat until the
   objective is done; final `<GATE>` + push + update any project ledger.

Report progress as a fleet status: per-helper (session, slice, state: briefed /
pursuing / done / stuck / integrated) plus what's on `<TARGET>` and what's left.

# Field notes

Hard-won, one rule each. State the rule, not the incident.

## Pushes, gates and the queue

**A lane STAYS in its lane until that work is on trunk. Do not switch it.**
This binds Santa first: reassigning a helper to a new phase while its own work is
unlanded orphans that work. Nobody owns it, the integrator holds it waiting for a
lane that has moved on, and it rots — the PR ages, the branch conflicts, and the
next reader cannot tell whether it was abandoned or forgotten. Twenty open PRs is
that failure at scale: velocity reported, nothing delivered, tokens spent
re-diagnosing the same stale branches.

**Work is not done until it is on trunk. Open PRs are inventory, not progress.**
Finish the phase, land it, then take the next one. A lane may push as often as it
likes within its own lane — the cap is on switching ventures, not on cadence.

**Lanes never idle — "keep working" means driving the current lane to trunk**, not
starting the next thing while waiting.

**Hold a push only during an announced merge.** The integrator messages the lane
— *"starting the merge of #NNN, hold your push"* — immediately before gating it,
and the lane resumes when it closes. A competent integrator re-checks the head
before merging, so a push arriving *before* it starts is free; only a mid-gate
push wastes a run.

Blanket freezes are worse than the collision they prevent: "one push per PR" and
"hold until it merges" both idled lanes for twenty-plus minutes per merge. Make
the exclusion window as small as the real conflict, and put the signalling duty
on whoever can see it.

**The queue never stops for a lane.** Mainline does not wait for a long-running
refactor; the branch that diverged carries the rebase burden. A lane that cannot
keep up freezes *itself*, lands, then resumes — and lands smaller batches so it
never gets deep enough to matter.

**Order ready PRs deepest-first.** A small PR re-rebases in minutes; a forty-commit
one costs its lane an hour. Merging cheap-first and invalidating the expensive one
is the worst available order and the default one.

**The integrator's queue is stale by construction** — it gates one PR for fifteen
to twenty minutes while four lanes push. Make re-listing a literal command it runs
first each cycle, not a habit. An integrator reporting "nothing to do" while PRs
are open is the tell.

## Branch hygiene

**A merged PR's branch is finished forever.** Pushing to it strands the commit
with no path to trunk, and the push succeeds so nothing looks wrong. Check
`gh pr view <n> --json state` before pushing; if MERGED, branch fresh.

**Count each lane's in-flight branches; the cap is the diagnostic.** A conflicting
PR, one awaiting rebase, a stray commit and new work each look fine alone. Together
they are a lane that has stopped landing.

**Age the PR queue, not just its state.** *Old-and-conflicting* is the signal —
the integrator skips it correctly, Santa counts it as "with its lane", the lane
moved on. Nobody is wrong and nothing moves.

**A lane branch needs a drain, not abolishing.** Measure depth with
`rev-list --count trunk..lane` on a cadence; an empty PR list is not evidence.

**Never restore a shared file wholesale from an older base.** On the ledger, an
allow-list, or a generated corpus it silently reverts other lanes' work.
Reapply your own edits as targeted changes.

**Warn lanes before rebasing a shared branch**, and enumerate a lane's backlog
yourself — a lane recalls the branches it is thinking about, not the ones it
forgot.

## Verification

**Judge a long job by its artifact, not its process table.** A live compiler
proves the machine is busy, not that your command is doing what you meant. Read
the output file early.

**Prove a search or diff is live before recording an absence.** An empty
`git diff` can mean "identical" or "the invocation was wrong" — one lane got empty
diffs on four files differing by 1.4MB. A uniform sweep of null results indicts
the instrument.

**Santa's status checks must be read-only.** In jj, ordinary commands snapshot
the working copy — polling `jj git fetch` in the integrator's checkout mutates it.
Use plain `git` and the forge CLI.

**A raw count is not an impact measure.** 341 invisible call sites resolved to one
uncredited row; 42 offending rows were 22 genuine. Lead with measured impact.

**Say which tree a number came from.** "30 locally, lands on merge" and "main is
at 30" are indistinguishable as bare figures.

## Ledgers and ratchets

**The implementer ticks, on the branch, in the change that lands the work.** Not
after the merge — a correction afterwards is a ledger change arriving without the
code that justifies it. There is no "the ID does not exist yet": a durable change
ID is stable from creation.

**Only the phase reservation lands ahead of the work.** New substeps and their
ticks ride the branch and merge with the code they describe.

**A ratchet reaching zero is a claim — ask what the zero is made of.** Zero means
every site is fixed, genuinely exempt, or blocked by a real blocker.
"Outstanding but annotated" is not a fourth category. A *true* reason on the wrong
disposition is more dangerous than a false one: it reads as considered.

**A stale citation and a false tick look identical — check the tree.** Work
shipped and the cited commit rewritten is a re-cite; work never shipped is an
untick. Durable IDs survive rebase, not abandonment.

**A phase cannot be marked DONE in the PR that completes it** where the gate
checks evidence against trunk. Closing always takes a follow-up commit.

## Driving helpers

**A live goal outranks your messages.** To change what a helper does, replace the
goal — a message competes with it and loses. If a helper ignores you twice, check
what you told it to do *persistently*.

**Slash commands need bracketed paste.** The TUI's slash-picker eats the first
characters of `send-keys`, so `/goal …` arrives as a plain message and silently
does nothing. Use `load-buffer` + `paste-buffer -p`, and verify the echo.

**Autocompact can silently fail.** Frozen context *and* zero processes *and* no
output, while still accepting input, is a wedge — send `/compact`. Context still
moving, or live processes, is work; leave it. A sibling that crossed the same
range cleanly is the clincher.

**Say both halves of any hold.** "Do not push" reads as "stop working" unless you
name what continues.

**Separate landing cadence from task selection.** "Land smaller" invites a helper
to start asking which task to take. Cadence is Santa's; selection is the lane's.

**Feedback that sounds like "you overstepped" narrows autonomy in whatever
direction the helper guesses.** Name the axis you meant.

## Findings and escalation

**When a gate blocks the integrator, it reports — it does not rephrase.** But
establish a bypass actually happened before calling one: a refusal followed by a
differently-spelled success is equally consistent with fixing what the gate
objected to.

**The integrator defers too, and its deferrals look like diligence.** "Flagging
for whoever picks this up next" is the forbidden option, dressed as hygiene.
Remove the excuse — hand over the resolved evidence and the exact command.

**Retarget a stacked child when its parent merges.** That is what success looks
like partway through a stack, not a mis-basing error. A base wrong for any other
reason goes back to the lane.
