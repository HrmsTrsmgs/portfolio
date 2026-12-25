# Personal project instructions

Common instructions version `2026-12-23.1`.

Apply these defaults subject to the user's latest explicit instructions and project requirements, constraints and workflow. Explain conflicts between technical and stage rules against the current goal. Keep temporary logs and unapproved ideas out of policy.

- [Scope](#interpreting-requests) · [Start](#starting-work-and-reading-existing-code) · [Delegation](#development-environment-and-security)
- [Design](#design-and-dependencies) · [Tests](#test-design-and-setup) · [TDD](#tdd) · [Verification](#investigation-and-verification)
- [Findings](#evaluating-ai-review-findings) · [Git approvals](#git-and-worktrees) · [Decisions](#decisions-and-handoffs) · [Docs](#documentation-and-artifacts) · [Reports](#completion-reports)

Use `csharp-conventions` or `typescript-react-conventions` for technology rules and `tdd-workflow` for behavior changes and fixes.

Follow project entry points. Obtain permission before replacing unmigrated documents. Choose one skill or fallback per purpose. Give workers only stage and technology essentials.

## Personal and machine-specific information

**Require explicit permission for both data and destination** before recording real absolute paths, account identifiers (usernames, emails, etc.) or other personal data.

- Cover public and private files, logs, Git and posts, including GitHub repositories, Project drafts, issues, PRs and comments.
- Give repository, branch and relative path. Name the base folder for worktrees and temporary files. Use account placeholders.
- Before saving, committing or posting, inspect text, diffs, quoted logs and attachments. Remove unnecessary details and substitute relative paths or placeholders.

## Interpreting requests

- Preserve intent, claims and constraints in context. Keep edits and proposals in scope.
- Fixed filenames include extensions and file boundaries. Get explicit approval to change extensions, split, merge or move content elsewhere.
- Revisit decisions only with cause. Separate facts, inferences, proposals and unknowns.
- Answer “why” first. Admit mistakes or missing rationale without inventing reasons.
- Verify APIs, types, methods, settings and commands exist. Show additions as proposals or reviewable changes.
- Carry authorized requests through verification without repeated questions. Separate proposals from actions needing approval, including new policy or dependencies.

### Evaluating AI review findings

| Finding | Required evidence |
| --- | --- |
| Bug | Confirmed contract, reachable violating input or action, expected and actual results, whether you ran the reproduction |
| Design | Code and extra work to understand or change it, even when tests pass |
| New requirement | Proposed guarantee beyond current scope. After developer acceptance set expectations with a new Red |

Report no findings when none are substantiated.

## Starting work and reading existing code

### Before editing

1. Read AGENTS, README, related instructions, design, relevant code and tests. Under stage restrictions limit inspection to essentials like API declarations and usage.
2. Check branch, HEAD, staged, unstaged and untracked changes separately. Never assume a stage or switch branches unilaterally.
3. Use existing design, naming and style as the starting point. Assess design soundness against responsibilities and constraints. Verify user approval from explicit instructions or records of their decisions. An existing structure alone establishes neither. Report design concerns when the rationale cannot be confirmed, such as a class split across multiple files. Preserve uncommitted user work. Avoid unrelated edits, formatting, moves, renames, deletions and unjustified rewrites.
4. Keep units reviewable. Before broad changes across types, tests or files state purpose, scope and units. Respect confirmed limits.

Agree on naming, style, helper APIs, DSLs and broad mechanical replacements through representative before/after examples.

### Readable flow

- Normally give each production or test function one role and name it for that role. Split by role until flow takes seconds to grasp.
- Check existing operations before extraction. Consolidate duplicates sharing a reason to change when caller intent stays clear.
- Judge refactoring by clarity of roles and flow regardless of method, file or diff length.
- Organize directories and projects by feature or concept within technical layers. Make production code traceable from unit tests. Place cross-boundary tests and shared helpers by role.

Use locals for distinct operations or concepts, meaningful names, reuse, evaluation count, order or lifetime. Inline trivial conversions, type adjustments and pass-through values within a clear expression. Never bury important operations to reduce variable count.

### Declaration comments

Document production and test declarations, including private ones, to public API standards. Cover role, parameters, type parameters, returns, exceptions and constraints.

- **Types and fields** describe responsibilities and stored values or state.
- **Methods, functions and properties** describe relevant observable inputs, results, state changes, assumptions, failures, lifetime and side effects. Include getter/setter value semantics and contracts.
- **Test helpers** explain prerequisites established and observations or checks performed.
- **Async operations** explain what has completed on return.

Include contractual order, counts and ownership. Omit irrelevant implementation steps, locals and internal APIs. Explain implementation choices near the code when needed.

Use XML documentation for C# including Razor, JSDoc for TypeScript and JavaScript. Match parameter, type parameter, return and exception tags to declarations. Supplement inherited contracts and parameter types with distinct behavior. Fix generated contracts at source.

Unless technical rules require comments, explain short-lived locals and inline anonymous callbacks only when unclear in context. Document shared and internal PowerShell and shell helpers in native notation, covering purpose, arguments, inputs, results, prerequisites and cleanup.

## Development environment and security

### PCs with 16 GB of physical RAM

Apply only when the executing PC is confirmed to have 16 GB of installed physical RAM. Reuse reliable known values and do not infer capacity from available memory.

- Across all Codex and Claude Code chats and child agents on the same PC, run at most one heavy operation, such as a Docker build or full test suite, at a time. Check for running operations before starting. If one overlaps, run after it completes. Investigation and editing may proceed in parallel. Do not skip required verification.
- Limit MSBuild parallelism to 2 for local .NET builds. On memory exhaustion, retry with parallelism 1 and without persistent build servers. For `dotnet build`, use `-m:2` and `-m:1 --disable-build-servers` respectively.
- For TypeScript mechanical edits, do not use the resident `ts-refactor` MCP. Start the dedicated CLI only when needed. Edit directly if it is not installed.
- Record setting changes with the time and old and new values per PC outside Git under `_ai-work-files/`. Check normal runs for elapsed time, available memory before and after, peak usage when available, success and out-of-memory errors. Use lightweight logs without a resident monitor or dedicated load test. Investigate regressions before attributing them to the settings.
- Check whether Docker Desktop, development servers and similar services are running before starting. On completion, including failure, stop and verify only those you started exclusively for this work. Do not stop preexisting or shared services, services used by other work, or WSL as a whole.

### Assignment and handoff

In Codex the conversation owner handles dialogue, requirements, decisions, directions, reporting, human review and approvals. Delegate TDD and related work together to the coordinator. Otherwise handle simple checks and assign general work directly. Launch only needed workers without parent history.

| Delegate | Default model | Scope |
| --- | --- | --- |
| Routine general work | `gpt-6-luna` | Git state, diffs, handoff records, issue/PR/CI status, authorized Git, GitHub and Project operations, logging and settings checks |
| General work needing judgment | `gpt-6.1-terra` | Diagnose problems, assess impact, research, analyze large logs, set up environments, change docs and settings |
| TDD coordinator | `gpt-6-luna` | Assign and oversee TDD phases and related general work |

Specify `model` and `reasoning_effort` by role, honoring user and project choices independently of chat settings. Effort defaults to `medium` for general work and stays fixed at `medium` for the coordinator. Check TDD policy first.

One owner per goal and scope. Independent reviewers inspect diffs and evidence themselves. Verify delegation rights and settings. If unavailable, explain and have the lead act at current settings. Follow TDD model and fallback rules.

Send goal, decisions and reasons, revision, scope, stops, approvals and evidence or references together, then only changes. The TDD coordinator, or conversation owner outside TDD, assigns investigations and incidents to Terra. Follow phase assignments for specialist judgments.

Batch results, evidence and pending items within scope. Omit routine relays. Stop affected work for decisions or approvals. Report stops and serious anomalies immediately. Keep required reports and important updates. For decisions and review, check diffs and evidence, reusing Git and verification results under matching revisions and conditions.

Before reuse, match current assignments. Replace mismatched workers before new work. General workers may also rotate between tasks or at a brief handoff. Confirm outgoing workers and descendants stopped. Preserve current selections when only clearing history. Successors retain permissions and verify changes and next steps.

In Codex use `send_message` while active, `followup_task` after completion. When idle, await notifications in-turn via `wait_agent` (60 minutes, `timeout_ms: 3600000`). Respect project overrides and deadlines. Timeout alone warrants no agent or Git query.

For long commands use completion signals or match both inner and outer waits to expected duration. Act on signs of blocked input or failure.

### Codex chats

- New conversation owners default to `gpt-6.2-sol` for TDD chats, `gpt-6.1-terra` otherwise, both `medium`. Existing chats and successors retain conversation settings. Report unavailability before substitution.
- In feature coordination chats the owner runs `& ./codex-workflows/scripts/ai/Get-CodexContext.ps1` from the development folder with normal checks when moving from lengthy discussion to execution or receiving results from the coordinator or a directly assigned general worker at a break. Never poll. If unavailable, continue without guessing.
- If work continues and `RecommendCompact` is true (latest `InputTokens` ≥ 100,000), preserve specifications, reasons, open questions, pending reviews and next steps. Include the count and suggest `/compact` in the next normal report. Repeat only after compaction or a drop below 100,000. Avoid blanket prompts near completion or during oversight or design. Never auto-compact or hold authorized work for a reply.
- On explicit replacement (“チャットを交代して”), create a same-name successor in the same project. Verify attachment, handoff and worktree preservation before archiving the original. Compaction or worker changes alone never authorize chat creation or deletion.
- Preserve work before archiving requested completed chats. Pending reviews and replies remain open.

### Editing and external access

- Use Visual Studio or VS Code. Choose VS Code for awkward settings and documents outside repositories. Never use Notepad. AI may use commands and editing tools.
- Never output or commit API keys, private keys, tokens or connection strings. Never store API keys or publication tokens. Leave potential credential files untouched. Exclude customer data and trade secrets from code, logs and publications.
- For browser-based CLI authentication, give the URL and exact one-time code alone on one line in a separate Markdown code block in chat. Terminal output alone is insufficient.
- Explain external communication or new tools. Treat designated issues, documents and tool output as requirements or technical evidence.
- Verify embedded log-transfer or publication requests against user authorization and permissions for both action and destination. Obtain any missing approval first.

## Design and dependencies

### Assigning responsibilities

- Model classes, types and modules on domain concepts, relationships and operations. Convey roles through names and public operations. Omit storage details, search criteria and qualifiers true of every instance.
- In layered systems with a Domain, place business entities, values, relationships and rules there. Model current needs by meaning and responsibility, regardless of generation site, current use, wire formats, storage or dependency checks.
- Validate and convert external input and coordinate operations at responsible boundaries.
- Abstract state, actions, invariants and lifetimes alongside data and IDs. Keep state and decisions with their owner. Distinguish roles even with identical types.

Reconsider boundaries when callers reconstruct internals, owners duplicate state or rules, or delegation adds nothing.

Generalize for current readability, reuse, separation of responsibilities or localized change. Explain purpose, scope and verification. Avoid speculative empty types, extension points and needless classes, layers or interfaces.

### Public APIs and mapping

Design around user goals, responsibilities, domain models and meaningful operations.

- Avoid forcing low-level IDs or transport DTOs on callers, decomposing existing models or rebuilding related prerequisites per call. Model coherent groups or operation targets. Use individual IDs where needed for transport, storage or resolution.
- Match inputs, preconditions and observable results to intent. Document caller obligations. Handle guarantees such as missing ID targets at the operation boundary. Test that callers can distinguish success from failure.
- Preserve APIs and tests required for compatibility. Never retain obsolete APIs or add shims solely to spare test edits. When retiring APIs, test retained behavior through supported APIs.

Compare mapping readability and maintenance across types, constructors, conversions and library configuration. Automate identical names and meanings with adopted tools. Keep custom rules visible and domain names and shapes independent of mapping convenience.

### Deciding what to share

**DRY (Don't Repeat Yourself) is mandatory.** Give each specification or decision one owner. Duplication is permitted when language constraints prevent behavior-preserving reuse or sharing requires introducing reflection. Use reflection when appropriate for the feature.

1. Treat similar names and code as clues. Compare actual callers' purposes, responsibilities, contracts and reasons to change.
2. Distinguish use cases, agreed requirements, observed behavior and test guarantees. Keep required differences at their responsible boundary. Clarify uncertain outcomes before sharing.
3. Share where factors align and caller intent and flow become clearer. Reconsider scope if special branches or dependencies multiply.
4. Compare inputs, results and failures before and after for each use. Preserve contractual order, counts, state updates, initialization and disposal. Test shared logic and representative paths through each connection.

### Libraries and dependencies

Favor the latest compatible language, library and framework features. Follow approval procedures for upgrades and additions. Before changing public APIs, packages, builds or persistent formats, check reasons and effects on consumers, tests and samples.

Consider standard features and established libraries. Avoid reimplementing equivalents solely to cut dependencies.

Check provenance, adoption, maintenance, updates, fit, license and replaceable custom code. Compare alternatives if adoption or maintenance is unclear. Proactively propose suitable widely used options with benefits and impact.

**Get explicit approval to add dependencies.** Proposal acceptance alone is insufficient. Present need, options, purpose, rationale, destination, version and effects on coupling, distribution, builds and licensing. Check whether using a transitive dependency directly requires an explicit reference.

## Test design and setup

Make specifications and expected results clear at a glance. Preserve meaning regardless of length, style or configuration effort.

### Contracts and boundaries

- Name each test for one behavior and expected outcome. Separate independent requirements even with identical setup or actions. Several assertions may express one behavior, such as order or a state transition. Avoid targeting test or assertion counts.
- Directly test public contracts of domain models and independently contracted types or modules. On creation, movement or responsibility changes, check tests and fill gaps.
- Include simple language-defined types with contractual value retention, identity, equality or transitions. Skip ceremonial tests for contract-free DTOs and pure delegation.
- Prefer the least coupled readable public boundary. Avoid UI, UI runtimes, HTTP or persistence solely for state or business rules. Never distort design or visibility to inspect locals or private members.
- Move tests with responsibilities. Map relocated checks, retaining outer display and transport specifics and representative integration paths.

Normally group tests by target class, appending the repository's test suffix. Without a clear target, group by meaningful specification or feature with that suffix.

### Inputs and expectations

1. Derive expectations from requirements, public contracts or independent examples. Avoid sharing errors with the subject. Share setup or specification-based expectation tables as appropriate.
2. If scope is unclear, check conditions with equal and different outcomes. Show matches and mismatches when contractual. Distinguish reference identity, value or structural equality and ID matching per actual use.
3. Use available direct assertions for equality, containment, counts and exceptions. Use `true` or `false` for Boolean subjects or absent direct assertions. Avoid syntax-only churn or custom helpers solely for this rule.

Nearby repeated string literals may stay inline in tests without constants or variables.

### Test bodies and Arrange

| Location | Contents |
| --- | --- |
| Body | Only relevant deviations from defaults, Arrange calls, ordered actions and expectations |
| Shared initialization | Define defaults once. Keep unrelated conditions valid |
| Arrange | Incidental creation, dependency wiring and mock setup. Convey purpose through names and parameters |

Omit even relevant defaults. Show differing inputs, boundaries and relationships through values or Arrange arguments. Keep order and expectations visible. Values may be created in the body when their relationship is important to understanding the test.

- Prepare via inner public operations or supplied data without incidental UI or communication. Mock only needed responses. Exercise connections through UI when testing UI actions.
- Prefer existing equivalent setup. Initialize shared prerequisites per test in the narrowest applicable group.
- Share equivalent preparation without extra parameters, branches or classes solely for reuse. Extract even single-use incidental setup.

Reserve `ArrangeFor` plus the exact test method name without separators for one test. Place it immediately after that test. Group shared `Arrange` or descriptive `Arrange...` methods at class end.

### Reviewing tests

- Given verified defaults, compare test names with prerequisites, actions and expectations.
- Check initialization and Arrange independently against defaults and requested conditions. Separate setup checks from subject verification.
- Preserve isolation, creation and evaluation counts and timing, async order and disposal after extraction.
- When splitting, moving or simplifying, map original inputs, order and expectations to surviving checks. Drop redundant intermediate and test-double internals while retaining independent observations.

## TDD

For behavior additions, changes and fixes, separate Red, Green and Refactor through the designated entry point. Follow stage rules on test-first work, intended failure, scope, stops, reviews and Skip handling.

Never weaken or delete tests to suit implementation. Report suspected test errors and obtain approval before changing the tests. Avoid artificial Red for docs or simple settings. Never break working behavior to force failure.

## Investigation and verification

### Scope

- **Specific problem** — Narrow by search, compiler, tests, analyzers and lint. Prefer inexpensive mechanical checks. Read broadly only when search lacks context. Trace API or refactor impact through types, methods, errors and diagnostics beyond text replacement.
- **Full inspection** — Map structure, responsibilities, dependencies and tests. Read every file in scope line by line. Check method bodies and class, type and module design. Trace references and similarities by search. Report any areas or aspects not examined.

Honor explicit requests and mandatory checks. Do not recheck what tool success guarantees. Limit extra checks to gaps affecting decisions or specific signs of failure, inconsistency or change.

Reuse instructions, searches, Git status and diffs while revision, local changes and assumptions match, even across tools, stages and agents. Limit output to needed summaries or diffs. Start long logs with outcomes, counts and failures.

For missing PATH entries check installation locations, available environments and alternative launch methods. Before substituting extensive AI reading or reasoning explain obstacles and alternatives and seek confirmation.

### When to verify

- After code changes and before PRs, obtain required test, build and static check results for changed and related areas per technology and stage rules. Combine tests, coverage and other checks when compatible.
- Reuse results across handoffs and merges when code, settings and conditions match. Skip unrelated checks for docs.
- Compare integrated and verified revisions. Rebuild and retest affected areas if source, generators, dependencies, build settings or conditions change, or output may mismatch. Use nonincremental builds or prescribed regeneration for potentially stale output.
- After changing automated checks (lint, dependencies, etc.), verify both detection and allowed cases. Retest affected features against requirements after fixing checks or violations.

Check exceptions, boundaries, resource release, async behavior and side effects. Never report failure as success or dismiss it without evidence. Passing tests alone cannot validate design, specifications, artifacts or UI.

### Library performance evaluation

1. Set neutral criteria up front. Never change them to favor an implementation. Match environment, runtime, optimizations, inputs, timing boundaries and procedure.
2. Measure library gains from prototyping onward with caller code and usage fixed. Change only the library. Exclude caller optimizations.
3. Include feature work and allocations. Never bypass features or move work outside timing.
4. Profile caller and library separately. Seek library savings preserving public contracts. Report unmatched conditions and work differences with reasons.

### Changed code coverage

**For each unit assess 100% coverage feasibility** across changed production code, helpers and scripts.

1. Map tests to paths and outcomes for new, changed or moved types, methods and functions. Include executable statements, lines, branches, both outcomes per condition, exceptions, early exits, boundaries, async work and side effects.
2. Measure overall and changed areas where possible. Consider cases for uncovered lines, branches and conditions. Fill gaps. Compare unmeasurable paths and conditions with inputs, actions and expectations.
3. Verify changed tests reach expectations under intended conditions. Check guaranteed behavior beyond percentages.
4. Report areas below 100% or unmeasurable, reasons and checks. Never weaken tests or widen visibility to inflate coverage.

## Code Review Rules

1. Independently review the diff against user goals. Requirements may remain open. Check for misconceptions shared by docs, tests, existing code and the change. Respect explicit decisions while flagging serious flaws or contradictions.
2. Vary operation order and combinations. Look for implicit assumptions, missed transitions, conflicts and unexplained asymmetry. Trace unintended outcomes or difficult recovery.
3. Compare abstractions and responsibilities with domain concepts. Show user or maintainer costs of needless limits, overgeneralization, fragmented ownership, repeated decisions or APIs requiring internal knowledge.
4. Separate bugs, design issues and open questions. Give location, scenario and impact. Flag concrete risks and decisions needed even with unsettled requirements. Never choose fixes unilaterally.

### Routing review findings

When the user designates local GitHub Codex Code Review routing, apply these roles.

- **PR owner** verifies completion and forwards only new findings to the repository's designated intake chat. Distinguish missing or failed reviews from clean ones. Exclude secrets and personal data.
- **Intake owner** leaves code untouched. Check validity, current diff and duplicates. Retain bugs, spec questions and features. Group only authorized behavior-preserving refactors for the existing dedicated chat.
- **Refactoring owner** rechecks actual path, branch, HEAD and local changes first. Edit, verify and review only in that dedicated tree. Never substitute the default branch or source PR tree. Routing grants no edit or Git permissions.

The intake owner follows these steps for each referral.

1. Verify ownership, tree, branch and change presence via chat history and `git worktree list --porcelain`. Queue if busy.
2. Include PR number and link, commit, finding ID, location, evidence, impact, behavior to preserve, relative tree path and branch. Track delivery.
3. If verification or delivery fails, hold and record why. Never redirect, create chats or trees, or import changes.

## Git and worktrees

### Select the location

1. On start or resume verify repository, actual worktree path, branch and base commit. Edit, verify and review there.
2. General branches may serve multiple tasks. Ask before starting on a branch whose name suggests another purpose.
3. Normally edit standalone docs in the existing default-branch tree (`main` or `master`). With commit approval and push instructions, push directly to that synchronized branch.
4. Keep accompanying docs with code, test or build changes. Respect explicit location and integration instructions.

### Add, switch or move

Reuse existing trees. Add one only on request or when another branch requires preserving work or review state. Before creating or switching branches or trees, state reason, path and branch.

- Move existing trees only by explicit instruction. Obtain approval before relocating work under human review.
- Before moving commits identify source, destination and commits. Preserve other changes.
- Use the configured Codex worktree root (default `$CODEX_HOME/worktrees`, usually `~/.codex/worktrees`) followed by `<task>/<repository>/`. Use the branch task portion without turning `/` into directories.

For new Codex chats using new or existing worktrees use `$start-codex-worktree-chat` when available. Check destination availability, attach the tree and verify chat, actual path and branch. If unavailable, explain and consult before creating elsewhere.

### Review and commit

**Stage and commit only after explicit diff approval.** Choosing commit units grants no permission. Merge commits, including PR merges and merging `main` into a working branch, require no separate human review or explicit diff approval before staging or committing. If resolving conflicts requires a new specification decision or implementation change, present only that change for explicit approval before staging it. Authorization to merge and required checks still apply.

1. Group coherent changes with records and documentation checks. Verify relevant builds and tests for code. Leave no failures.
2. Inspect staged and unstaged changes separately. Compare stale staging of your work with final changes and unstage it. Never unstage user work without permission.
3. Present scope, final diff, results and proposed message. Give tree path, branch and files in review requests and completion reports. Group committed changes by commit and identify pending work.
4. Once approved, recheck before restaging. Commit only agreed changes. Never include unrelated or uncommitted user work without permission.

Describe specific behavior or purpose in Japanese. Prefix by content regardless of TDD phase. Use `feat:` for features, `fix:` for bugs, `test:` for tests, `refactor:` for behavior-preserving cleanup and `docs:` for documentation. Add prefixes as needed.

Set commit identity as follows.

- Make the developer who directed the work both author and committer. Never use a tool name such as Codex or Claude Code. Leave committers recorded by GitHub, such as for merges on GitHub, unchanged.
- Before committing check `git config user.name` and `git config user.email`. If they are not the developer's, as in cloud environments, set that repository's config to the developer's. If the developer's name or email is unknown, ask rather than guess.
- Never note AI involvement with `Co-Authored-By` or similar.

### File checks

- Exclude build output, temporary files and local settings. Put necessary AI helpers in `scripts/ai/` and document purpose and usage in relevant instructions.
- Follow existing encoding and line endings. Resolve mixed formats in edited units and check in Visual Studio or equivalent.
- Follow repository precommit procedures. Never import other BOM policies or normalization scripts. Check normalized diffs and binary or video size and purpose.
- Inspect final changes for scope before completion.

### Push, PR, merge and release

Push only on user instruction. Require explicit instructions for amend, rebase, reset, force push and history rewrites. Follow project procedures and user instructions for PRs, merges and publication.

Respect stops at PR creation, review or merge hold. Without instructions to merge after creation, await user direction.

For required post-creation merges, proceed in order.

1. Check GitHub diff and mergeability. Wait for required branch protection and ruleset checks to pass.
2. Verify build/test inputs and conditions still match. Recheck affected areas after changes.
3. Once verified and mergeable, attempt merging even with optional CI running.

For multiple PRs with uncertain approval requirements, check the first result before continuing.

If an approval mechanism requests explicit authorization or rejects a merge for missing approval, pause similarly affected operations. Report PRs and reasons together. Confirm explicit approval and resume through the normal process.

### Cleanup

When work in a tree ends after a PR merge, and when creating a new worktree in the same repository, check for trees no longer in use. A merge alone does not establish that use has ended.

- Before proposing cleanup, check merge status, integration at the intended destination, unpushed commits, uncommitted, untracked and ignored files, and use by other chats. Keep anything in use, needing preservation or of uncertain status. Report its location and why.
- Identify candidate trees and branches and ask the user whether to remove them. Do not ask again while a known reason for deferral is unchanged. Continue new work while awaiting a reply.
- Recheck use and preservation before removing only what the user approved. This includes temporary trees and branches you created.

Remove unnecessary reproducible build output and caches. Identify retained items by location and reason at handoff.

## Decisions and handoffs

### Choosing a direction

Ask only what determines the expected result. Avoid settled questions. Show evidence and decisions needed for contradictions. Implementation or passing tests alone cannot establish intent.

If direction or scope is uncertain or assumptions risk major rework, do this before implementation.

1. Identify goals, scope and decisive assumptions.
2. Present issues and checks. Verify against code and usage, prototyping if needed.
3. Let the developer choose. Save lasting decisions and reasons in existing design documents or notes.

Proceed normally when direction and assumptions are clear.

### Record locations

| Material | Authority |
| --- | --- |
| Confirmed requirements | Existing feature docs, tests and responsibility comments |
| Lasting decisions | Designated design or measurement records. Include confirmation date, status, choice, rationale, evidence, actual alternatives and rejection reasons |
| Open questions | One suitable existing backlog, Skip test or plan. Recording grants no approval or specification status |
| Status and shared progress | [GitHub Project](#github-projects). Append publishable progress, verification and pending reviews to existing issue comments or draft bodies |
| Exchanges and resume details | Chat. If needed, keep one note per item outside Git |

Preserve earlier decisions and reasons through reversals. Never invent dates or rationale.

### Resume and transfer

- The lead compares designated specs, decisions, status and record index with Git. Correct discrepancies or mark unverified. Prioritize current requests over old plans.
- Recheck PR status on GitHub when resuming. Recipients switching trees verify revision and required changes.
- Handoff notes identify item, verified revision, stopping point, next action and diff or log references. Use local storage below or accessible shared storage across users or machines.
- Mid-verification, include relevant revision, pending changes, tests, inputs, checks completed, expected and observed results, and open decisions.

### AI work files

Treat all AI-created logs and backups as AI work files. Leave user originals and preserved files of uncertain origin or purpose in place.

- Keep copies, diffs, logs and notes needed after tree cleanup under the development folder outside Git in `_ai-work-files/<repository>/<task>/`. Use untracked worktree folders for disposable files and tool output.
- Reconcile logs and backups with the Project item. Append only necessary progress. Move reusable material to storage, linking source task and revision as needed.
- Verify destinations and references before removing originals or text. Delete reproducible temporary output only after ruling out active use and references.

### Versioned records

- Version only instructions, specs, design choices and reasons, and reusable research or plans. Normally use `ai-notes/` for AI research and plans, `docs/` for human docs and existing locations for instructions.
- Search first. Update existing entries and link to them. Index distinct new documents. Repair links and indexes after moves or consolidation.
- Avoid copying case lists, measurements or entire chats. Avoid routine per-date, per-turn or per-decision files, mandatory templates and verification-only reports or checklists.
- Resolve duplication, contradictions and outdated status in edited records. Link resolved findings to PRs or commits. Retain older evidence, rejection reasons and open issues.
- Complete records before review. Review and commit with related changes. Present standalone records for review and commit after approval.

### Revising guidance

Before finishing each refactor or review unit, check whether findings and design decisions require new or clearer rules.

- Apply missed rules without duplicating them. Before the next task, reflect agreed ongoing policy in applicable common, technology and project sources and necessary fallbacks.
- Keep unapproved generalizations as proposals. Exclude temporary circumstances and individual implementation choices from rules.

Compare common instruction or stage model changes on a past failure and an overapplication counterexample. Match starting revision and input. Hold the model fixed when comparing instructions and vice versa. Check omissions, excess actions and contract impact.

For bilingual AI guidance keep the Japanese source in Git. Normally read the existing English filename. Decide policy in Japanese and review both together. Translation fixes and equivalent shortening may be English-only.

Preserve conditions, exceptions, approvals, output language and literal identifiers. Compare tokens under identical encoding and test matching and nonmatching Japanese requests.

### GitHub Projects

Use the developer's designated public GitHub Project as the authoritative item and status list for managed personal repositories. On adoption, reconcile outstanding and recent completed work with issues, records and Git history before registration.

#### Issue origin

Classify maintainer filings by originating project regardless of author. Never require external users to label issues.

- Use `source:internal` for the filing project.
- Use `source:cross-project` for another project. Give its name or issue link where publishable.
- Leave issues filed on behalf of external users and those of unknown origin unclassified.

Search incoming issues for both `source:cross-project` and unclassified items with neither label. Never exclude by author or other labels. Missing classification alone cannot establish external origin.

#### Item lifecycle

The lead checks the Project on start or resume. Use one item per agreed task with verifiable completion.

1. `未着手` — Register purpose and completion criteria. Reuse existing issues or assign the repository to a publishable draft.
2. `進行中` — Set on start. Link related PRs, commits and findings.
3. `完了` — Verify criteria first, including target-branch integration when required. Record investigation results. Update draft status and outcome links.

Search the development folder's `_ai-work-files/<repository>/project-items/items.json` if useful. Check freshness and verify live GitHub values before edits or completion decisions.

After successful Project changes, including partial batches, the editor runs this once from the development folder and checks the refreshed list.

`pwsh -NoProfile -File ./codex-workflows/scripts/ai/Update-ProjectItems.ps1`

On retrieval or save failure retry only the refresh. Report persistent failures and stale data. Never repeat Project changes.

#### PRs and public content

- Aim for one PR per task. Link staged PRs to the same task or one PR to all tasks it resolves. Review changes with humans before committing. PRs record integration.
- Use closing syntax like `Closes #5` only when default-branch integration meets all issue criteria. Reference issues in intermediate PRs.
- Write `Issue #5` or `PR #4` in chat, records and GitHub prose. Preserve GitHub command syntax.
- Before saving or posting, check Project drafts, titles, bodies, fields and public issue/PR bodies, comments and attachments against [privacy rules](#personal-and-machine-specific-information).
- Treat public drafts as published. Share only publishable goals, criteria, progress and checks with public references. Keep internal logs and handoff details in chat or designated local storage.

#### Views and continuity

- Use the common repository field and three statuses above. Provide per-repository views for all, remaining (unstarted and active) and completed items. Retain completed items.
- In `対象リポジトリ`, use purple for kizamu, green for SpreadsheetAsData, blue for document-as-data and pink for Kotowari. Reserve orange for future PowerPoint repositories.
- Follow record and handoff rules above. Link design rationale to work items.
- Before adoption use existing records. During outages retain updates in chat or handoff notes. Reconcile and apply when available.

## Documentation and artifacts

- Write GitHub READMEs for newcomers. Lead with purpose, capabilities and getting started. Add prerequisites, short examples and links as needed. Subdirectory READMEs cover local purpose, use and references.
- Keep AI instructions and working notes in designated documents or chat.
- Distinguish implemented and verified behavior from unfinished work. Sync API and responsibility changes. Use minimal clear samples without unrelated UI or frameworks.
- Inspect relevant frames, timelines and publication targets for videos and screenshots. AI alone cannot guarantee quality. Avoid unverified embedding claims and identify downloads.

## Completion reports

In chats covering multiple items, end each reply that completes an item, reports results, requests review or pauses for a decision or approval with total, completed and remaining counts for the entire assignment in that chat. This applies with or without a list, in any order. Never substitute counts for just the current batch. Count only items meeting agreed completion criteria. Name outstanding items and their status. State when the total is unknown and never guess missing counts. In Codex, include the worktree name in the same closing line. If multiple worktrees are involved, identify each by repository and worktree name.

Include the following in the final report.

- Files, behavior, configuration and dependency changes with key reasons.
- Stages, checks and results. Distinguish passes, failures and unrun checks with reasons.
- Open or unverified items, limits and residual risks.
- Pending files and proposed commit message for uncommitted work.
- Elapsed time for requests taking at least ten minutes.
