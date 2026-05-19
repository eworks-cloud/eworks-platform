# claude-mem × AIOX-Core Integration Guide

> **Persistent memory for story-driven AI agent development**

---

## Table of Contents

1. [Overview](#1-overview)
2. [How It Works](#2-how-it-works)
3. [Installation](#3-installation)
4. [Per-Agent Memory Patterns](#4-per-agent-memory-patterns)
5. [Key Use Cases with Examples](#5-key-use-cases-with-examples)
6. [Skills Reference](#6-skills-reference)
7. [MCP Tools in AIOX Context](#7-mcp-tools-in-aiox-context)
8. [Configuration Reference](#8-configuration-reference)
9. [Updating claude-mem](#9-updating-claude-mem)
10. [Troubleshooting](#10-troubleshooting)

---

## 1. Overview

### The Problem: Stateless Agents in a Stateful Process

AIOX-Core is built around continuity — stories flow through a pipeline of specialist agents (@sm → @po → @dev → @qa → @devops), architectural decisions constrain future implementation, and sprint context shapes every task. But each Claude Code session starts with a blank slate. Without memory, every agent re-discovers the same constraints, re-debates the same trade-offs, and risks contradicting decisions made in earlier sessions.

### The Solution: claude-mem as the Platform's Long-Term Brain

**claude-mem** adds a persistent memory layer that survives across Claude Code sessions. It automatically captures structured observations from agent activity — decisions, progress, handoffs, findings — and surfaces them at the start of every subsequent session. Agents don't have to be told what was decided before; the memory system tells them.

### Why These Two Are a Perfect Pair

| AIOX-Core Need | claude-mem Capability |
|---|---|
| Decisions made by @architect must constrain @dev sessions weeks later | `architecture_decision` observations persist indefinitely, surfaced by semantic search |
| @qa findings must be visible to @dev in the next sprint | `qa_finding` observations loaded at `SessionStart` |
| @sm sprint decisions must reach @po without manual re-briefing | `sprint_decision` observations injected into every relevant session |
| Constitutional violations must be remembered to prevent recurrence | `constitution_violation` observations with `gotcha` concept tags |
| Agent handoffs must carry full context even across days | `agent_handoff` observations with story state snapshots |
| Story progress must survive interrupted sessions | `story_progress` observations recorded at every checkpoint |

The combination turns a sequence of independent agent sessions into a coherent, learning development team with institutional memory.

---

## 2. How It Works

### Combined Data Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│                        AIOX-Core Sprint Cycle                       │
│                                                                     │
│  @sm  ──► @po  ──► @dev  ──► @qa  ──► @devops                     │
│   │        │        │         │          │                          │
│   │        │        │         │          │  each agent is a         │
│   │        │        │         │          │  separate Claude session │
└───┼────────┼────────┼─────────┼──────────┼──────────────────────────┘
    │        │        │         │          │
    ▼        ▼        ▼         ▼          ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     claude-mem Lifecycle Hooks                      │
│                                                                     │
│  SessionStart ──► UserPromptSubmit ──► PreToolUse                  │
│       │                                    │                        │
│       │  inject prior context              │  rate-limit / filter   │
│       ▼                                    ▼                        │
│  [memory injected         PostToolUse ──► Stop                     │
│   into system prompt]          │              │                     │
│                                │              │  flush pending obs  │
│                        compress tool          ▼                     │
│                        results (Haiku)  [session closed]            │
└────────────────────────┬────────────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────────────┐
│                      Observation Storage                            │
│                                                                     │
│   Structured JSON observations (mode: aiox)                        │
│                                                                     │
│   ┌──────────────────┐        ┌──────────────────────────────────┐ │
│   │     SQLite       │        │        ChromaDB (vectors)        │ │
│   │                  │        │                                  │ │
│   │  - timeline      │        │  - semantic similarity search    │ │
│   │  - exact match   │        │  - cross-session recall          │ │
│   │  - type filter   │        │  - concept tag clustering        │ │
│   └──────────────────┘        └──────────────────────────────────┘ │
│                                                                     │
│   Observation types (aiox mode):                                   │
│   story_complete  story_progress  story_blocked  sprint_decision   │
│   architecture_decision  tech_stack_choice  qa_finding  qa_pass    │
│   deployment  agent_handoff  constitution_violation  prd_update    │
│   data_model_change  security_gate  api_contract                   │
└─────────────────────────────────────────────────────────────────────┘
                         │
                         ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    Next Agent Session (any agent)                   │
│                                                                     │
│  SessionStart injects:                                              │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │ ## AIOX Memory Context                                      │   │
│  │                                                             │   │
│  │ Recent stories completed: 3                                 │   │
│  │ Last active story: STORY-2.4-payment-gateway               │   │
│  │ Architecture decisions in memory: 12                        │   │
│  │ Open QA findings: 2                                         │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                     │
│  + up to 60 matching observations from SQLite + ChromaDB           │
└─────────────────────────────────────────────────────────────────────┘
```

### Observation Lifecycle (Detail)

```
Agent writes/speaks  ──► PostToolUse hook fires
                              │
                              ▼
                     Claude Haiku compresses
                     tool result into observation
                              │
                              ▼
                     Structured JSON written to SQLite
                     + embedded into ChromaDB
                              │
                        ┌─────┴──────┐
                        │            │
                   timeline      semantic
                   queries       search
                        │            │
                        └─────┬──────┘
                              │
                              ▼
                     Surfaced at next SessionStart
                     (filtered by include_types in aiox.json)
```

---

## 3. Installation

The `vendor/claude-mem` submodule is already registered in this repository. Follow these steps to activate it in your local environment.

### Step 1 — Initialize the Submodule

```bash
# From the repository root
cd /path/to/eworks-platform

git submodule update --init --recursive vendor/claude-mem
```

### Step 2 — Install claude-mem

```bash
npx claude-mem install
```

This installs the claude-mem hooks into your Claude Code configuration (`~/.claude/`) and registers the MCP server. You should see output confirming:
- Hook registration for all 6 lifecycle events
- MCP server `claude-mem` added to your config
- SQLite and ChromaDB storage initialized

### Step 3 — Activate the AIOX Observation Mode

Set the environment variable in your shell profile (`.bashrc`, `.zshrc`, etc.):

```bash
export CLAUDE_MEM_MODE=aiox
```

Or set it project-locally using a `.env` file or your shell session:

```bash
# For a single terminal session
CLAUDE_MEM_MODE=aiox claude
```

### Step 4 — Verify the aiox.json Mode File is in Place

The custom mode config lives at:

```
vendor/claude-mem-config/modes/aiox.json
```

claude-mem discovers mode files by scanning paths registered in its configuration. Confirm the vendor config path is registered:

```bash
npx claude-mem config show
# Should list: vendor/claude-mem-config/modes/aiox.json
```

If the path is not listed, register it:

```bash
npx claude-mem config set modes_path vendor/claude-mem-config/modes
```

### Step 5 — Verify the Integration

Start a new Claude Code session and check that the AIOX Memory Context header appears in the session-start output. On a fresh install you will see zero counts — that is expected.

```
## AIOX Memory Context

Active agent session loading prior story progress and decisions.

Recent stories completed: 0
Last active story: (none)
Architecture decisions in memory: 0
Open QA findings: 0
```

---

## 4. Per-Agent Memory Patterns

Each AIOX agent has a distinct role. The table below describes what each agent **reads from memory** at session start (to gain context) and what each agent **writes to memory** during its work (to benefit future sessions).

---

### @sm — Scrum Master

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `story_blocked`, `sprint_decision`, `constitution_violation` | Identify blockers before sprint planning; avoid repeating decisions |
| **Writes** | `sprint_decision`, `agent_handoff` | Record sprint goals, priority changes, and handoff to @po |

**Example write:**
```
sprint_decision: "Epic 3 stories deprioritised in favour of payment gateway stability.
STORY-2.4 promoted to sprint head. Rationale: SLA contractual obligation."
concepts: [decision, why-it-exists]
```

---

### @po — Product Owner

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `sprint_decision`, `prd_update`, `story_blocked`, `qa_finding` | Understand current requirements baseline and open issues |
| **Writes** | `prd_update`, `story_progress`, `agent_handoff` | Record requirement changes; confirm story acceptance criteria; hand off to @dev |

**Example write:**
```
prd_update: "Added NFR: payment callback must complete within 2s under 1000 concurrent users.
Added to STORY-2.4 acceptance criteria."
concepts: [what-changed, why-it-exists]
```

---

### @analyst

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `prd_update`, `data_model_change`, `architecture_decision` | Understand existing requirements and constraints before analysis |
| **Writes** | `prd_update`, `sprint_decision` | Record analysis findings; translate business needs into documented requirements |

---

### @pm — Project Manager

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `sprint_decision`, `story_complete`, `deployment`, `story_blocked` | Status overview across all epics |
| **Writes** | `sprint_decision`, `prd_update` | High-level roadmap decisions; scope changes |

---

### @architect

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `architecture_decision`, `tech_stack_choice`, `api_contract`, `data_model_change` | Load the full technical baseline before designing |
| **Writes** | `architecture_decision`, `tech_stack_choice`, `api_contract` | Record every design decision with rationale and trade-offs |

**Example write:**
```
architecture_decision: "Adopted event-driven pattern for payment processing via Redis Streams.
Synchronous REST retained only for initiation. Async callbacks via webhook.
Trade-off: operational complexity increases; consistency and throughput improve."
concepts: [decision, trade-off, why-it-exists]
```

> **Critical:** Every `architecture_decision` and `tech_stack_choice` written by @architect becomes a constitutional constraint for @dev. These observations are loaded by default in `context_injection.include_types`.

---

### @data-engineer

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `data_model_change`, `architecture_decision`, `tech_stack_choice` | Load existing schema and architectural constraints |
| **Writes** | `data_model_change` | Record every migration, schema change, and data model evolution |

**Example write:**
```
data_model_change: "Added `payment_events` table (migration 0042). Stores webhook payloads.
Indexed on (provider, event_type, created_at). Partitioned by month.
How-it-works: append-only; consumers use cursor-based polling."
concepts: [what-changed, how-it-works, trade-off]
```

---

### @dev — Developer

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `architecture_decision`, `tech_stack_choice`, `api_contract`, `data_model_change`, `prd_update`, `qa_finding`, `story_blocked` | Load all constraints before writing code |
| **Writes** | `story_progress`, `story_blocked`, `api_contract`, `agent_handoff` | Checkpoint progress; record blockers; define API contracts; hand off to @qa |

**Example write (progress checkpoint):**
```
story_progress: "STORY-2.4: Implemented PaymentService.initiate() and callback handler.
✅ Unit tests passing. ✅ Redis Streams producer integrated.
⬜ Webhook retry logic pending. ⬜ Integration tests pending."
concepts: [what-changed, how-it-works]
```

**Example write (handoff):**
```
agent_handoff: "@dev → @qa for STORY-2.4.
Scope: PaymentService + webhook handler. Branch: feature/story-2.4-payment-gateway.
Known risks: Redis connection pooling under load not yet stress-tested."
concepts: [how-it-works, what-changed]
```

---

### @qa — Quality Assurance

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `story_progress`, `agent_handoff`, `qa_finding`, `architecture_decision` | Load the implementation context and any prior findings |
| **Writes** | `qa_finding`, `qa_pass`, `agent_handoff` | Record all findings; confirm pass; hand off to @devops |

**Example write (finding):**
```
qa_finding: "STORY-2.4: PaymentService.initiate() does not validate currency code format.
Accepts 'XYZ' (invalid ISO 4217). No test coverage for invalid currency.
Pattern: input validation gaps recurring across payment endpoints — see STORY-1.8."
concepts: [problem-solution, gotcha, pattern]
```

**Example write (pass):**
```
qa_pass: "STORY-2.4 passed QA. All acceptance criteria confirmed.
Coverage: 94%. No open critical findings. Ready for deployment."
concepts: [acceptance-criteria-met, what-changed]
```

---

### @devops

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `qa_pass`, `agent_handoff`, `deployment`, `security_gate` | Load deployment readiness state and prior deployment history |
| **Writes** | `deployment`, `security_gate` | Record every deployment event and security scan result |

**Example write:**
```
deployment: "STORY-2.4 deployed to production. Tag: v2.4.0. Pipeline: #441.
Redis Streams consumer group created. Feature flag: payment_gateway_v2=true.
Rollback: feature flag disable + migration rollback script at db/rollback/0042.sql."
concepts: [what-changed, how-it-works]
```

---

### @ux-design-expert

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `prd_update`, `story_progress`, `api_contract` | Understand current requirements and backend interfaces |
| **Writes** | `prd_update` | Record UX decisions, accessibility requirements, and design constraints |

---

### @squad-creator

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | `sprint_decision`, `story_complete`, `architecture_decision` | Understand project scope and technical landscape |
| **Writes** | `sprint_decision` | Record team structure decisions and role assignments |

---

### @aiox-master

| Direction | Observation Types | Purpose |
|---|---|---|
| **Reads** | All types | Full project memory for orchestration and oversight |
| **Writes** | `constitution_violation`, `sprint_decision` | Record constitutional gate events; override sprint decisions when needed |

---

## 5. Key Use Cases with Examples

### Use Case 1 — Architectural Decision Travels to @dev Three Sessions Later

**Session 1** — @architect designs the payment service:

```
architecture_decision stored:
  "Use Redis Streams (not Kafka) for payment event pipeline.
   Rationale: team Redis expertise, lower ops overhead at current scale.
   Trade-off: no schema registry; payload versioning is manual."
```

**Session 2** — @dev starts STORY-2.4 in a new Claude Code session. The `SessionStart` hook fires and injects:

```
## AIOX Memory Context

Architecture decisions in memory: 1

🏗️ [architecture_decision] Use Redis Streams (not Kafka) for payment event pipeline...
```

@dev does not need to ask "which message broker are we using?" — the answer is already in context. The `No Invention` constitutional law is automatically enforced: memory prevents @dev from inventing an alternative.

---

### Use Case 2 — @qa Finding Prevents Repeated Bug in Future Stories

**Session 3** — @qa finds an input validation gap in STORY-2.4:

```
qa_finding stored:
  "PaymentService.initiate() does not validate currency code format.
   Pattern: input validation gaps recurring across payment endpoints."
  concepts: [problem-solution, gotcha, pattern]
```

**Session 4** — @dev starts STORY-3.1 (refunds endpoint). At `SessionStart`, the qa_finding is loaded:

```
🧪 [qa_finding] Input validation gaps recurring across payment endpoints...
```

@dev proactively adds ISO 4217 validation to the refunds endpoint before @qa even reviews it, breaking the recurring defect pattern.

---

### Use Case 3 — Interrupted Story Resumes Without Re-briefing

**Session 5** — @dev gets 60% through STORY-2.4 and the session ends unexpectedly:

```
story_progress stored:
  "STORY-2.4: ✅ PaymentService.initiate() done. ✅ Redis producer done.
   ⬜ Webhook retry logic pending. ⬜ Integration tests pending."
```

**Session 6** — @dev resumes. `SessionStart` injects the progress observation. @dev continues immediately from the checkpoint without re-reading the full story file.

---

### Use Case 4 — @sm Sprint Retrospective With Full History

@sm runs the `timeline-report` skill to generate a sprint retrospective:

```bash
# Inside a Claude Code session
/skill:timeline-report
```

claude-mem queries the full timeline of observations from the sprint, including:
- All `story_progress` and `story_complete` events
- `qa_finding` counts and resolution status
- `deployment` events
- Any `constitution_violation` or `story_blocked` events

The result is a factual, evidence-based retrospective — not a summary written from memory.

---

### Use Case 5 — Constitution Violation Creates Institutional Memory

**Session 7** — @dev attempts to use `require()` in a TypeScript file, triggering the `Absolute Imports` constitutional law. @aiox-master records:

```
constitution_violation stored:
  "BLOCK: Absolute Imports gate triggered in src/payments/handler.ts.
   Developer used require() instead of ES module import.
   Pattern: CommonJS require() usage appearing in 3 stories now — potential systemic issue."
  concepts: [gotcha, pattern, why-it-exists]
```

All future @dev sessions load this observation. The recurrence rate drops to zero because the context makes the rule explicit and memorable.

---

### Use Case 6 — @devops Confirms Deployment Readiness Without Manual Checklist

@devops starts a deployment session. `SessionStart` injects:
- The `qa_pass` for STORY-2.4 (confirming QA sign-off)
- The `agent_handoff` from @qa (confirming handoff intent)
- Prior `deployment` observations (confirming the rollback procedure used last time)

@devops has everything needed to deploy confidently without hunting through Slack or story files.

---

## 6. Skills Reference

claude-mem provides 9 skills. This section maps each skill to the AIOX agents most likely to use it.

### `mem-search` — Semantic Memory Search

**Primary agents:** @dev, @qa, @architect, @data-engineer

Search memory for relevant past observations before starting work.

```bash
/skill:mem-search "payment gateway architecture decisions"
/skill:mem-search "QA findings for input validation"
/skill:mem-search "Redis Streams configuration"
```

Use this at the start of any session to supplement what `SessionStart` injected automatically.

---

### `make-plan` — Memory-Informed Planning

**Primary agents:** @sm, @po, @dev

Generate a task plan grounded in prior observations.

```bash
/skill:make-plan "implement webhook retry logic for STORY-2.4"
```

The plan will reference prior architecture decisions, qa_findings, and story_progress observations rather than reasoning from scratch.

---

### `do` — Execute With Memory Checkpointing

**Primary agents:** @dev

Execute a task while automatically writing `story_progress` observations at key checkpoints.

```bash
/skill:do "implement PaymentService.callback() per the API contract in memory"
```

Ensures progress is persisted even if the session ends mid-task.

---

### `learn-codebase` — Codebase Comprehension

**Primary agents:** @architect, @dev (first session on a new area)

Systematically explore a directory or module and store structural observations.

```bash
/skill:learn-codebase src/payments/
```

Produces `how-it-works` observations that all subsequent agents can query.

---

### `knowledge-agent` — Persistent Q&A Agent

**Primary agents:** @aiox-master, @sm, @pm

Ask questions that are answered from memory rather than re-analysing files.

```bash
/skill:knowledge-agent "what is the current deployment status of Epic 2?"
/skill:knowledge-agent "which architecture decisions constrain the billing module?"
```

---

### `timeline-report` — Sprint / Story Timeline

**Primary agents:** @sm, @pm, @aiox-master

Generate a chronological report of observations filtered by type, agent, or story.

```bash
/skill:timeline-report
# Full sprint timeline

/skill:timeline-report --type qa_finding,qa_pass
# QA activity only

/skill:timeline-report --story STORY-2.4
# Full history for one story
```

---

### `smart-explore` — Focused Code Exploration

**Primary agents:** @dev, @qa, @data-engineer

Explore a specific code path or file tree with memory-guided focus, avoiding areas already understood.

```bash
/skill:smart-explore "find all places where payment events are published"
```

---

### `babysit` — Long Task Monitoring

**Primary agents:** @devops, @dev (CI/build tasks)

Monitor a long-running process and write observations when it completes or fails.

```bash
/skill:babysit "npm run test:integration"
```

Results are stored as `qa_finding` (on failure) or `qa_pass` (on success) observations.

---

### `version-bump` — Version Management

**Primary agents:** @devops

Bump version numbers and record the change as a `deployment` observation.

```bash
/skill:version-bump patch
```

---

## 7. MCP Tools in AIOX Context

claude-mem exposes 4 MCP tools accessible directly inside Claude Code sessions. Use these inside story implementation sessions for precise memory queries.

### `search` — Semantic + Keyword Search

```
Tool: mcp__claude-mem__search
```

**In AIOX context:** Use `search` when you need to retrieve a specific decision, finding, or contract that may not have been injected at session start (e.g., older observations beyond the `max_observations: 60` limit).

```
# Example: @dev needs the exact API contract for the payment callback
search("payment callback API contract endpoint schema")

# Example: @qa reviewing whether a finding was previously reported
search("currency validation finding STORY-1")
```

---

### `timeline` — Chronological Event Log

```
Tool: mcp__claude-mem__timeline
```

**In AIOX context:** Use `timeline` to understand the sequence of events for a story or module — useful for @sm retrospectives and @devops deployment history.

```
# Full timeline for Epic 2
timeline(filter_type=["story_progress","story_complete","deployment"], limit=50)

# All QA activity in the last sprint
timeline(filter_type=["qa_finding","qa_pass"], since="2025-01-13")
```

---

### `get_observations` — Retrieve by ID or Type

```
Tool: mcp__claude-mem__get_observations
```

**In AIOX context:** Use `get_observations` to fetch the full body of a specific observation type — e.g., all `constitution_violation` records to audit compliance.

```
# All constitution violations ever recorded
get_observations(type="constitution_violation")

# All architecture decisions
get_observations(type="architecture_decision")

# All agent handoffs in the current sprint
get_observations(type="agent_handoff", since="2025-01-13")
```

---

### `build_corpus` — Rebuild Vector Index

```
Tool: mcp__claude-mem__build_corpus
```

**In AIOX context:** Run after importing a batch of historical observations (e.g., onboarding a new developer with existing project memory) or after a ChromaDB corruption event.

```
# Rebuild the full vector corpus
build_corpus()
```

This is an admin/maintenance operation — not part of normal agent workflow.

---

## 8. Configuration Reference

### Environment Variables

| Variable | Default | Description |
|---|---|---|
| `CLAUDE_MEM_MODE` | `default` | Observation mode to activate. Set to `aiox` for this project. |
| `CLAUDE_MEM_DB_PATH` | `~/.claude-mem/mem.db` | Path to the SQLite database file. |
| `CLAUDE_MEM_CHROMA_PATH` | `~/.claude-mem/chroma` | Path to the ChromaDB vector store directory. |
| `CLAUDE_MEM_MAX_OBSERVATIONS` | `60` | Maximum observations injected at session start (overridden by `aiox.json`). |
| `CLAUDE_MEM_HAIKU_MODEL` | `claude-haiku-*` | Model used for background observation compression. |
| `CLAUDE_MEM_LOG_LEVEL` | `info` | Logging verbosity (`debug`, `info`, `warn`, `error`). |
| `CLAUDE_MEM_DISABLE` | `false` | Set to `true` to disable all hooks (useful for one-off non-project sessions). |

### aiox.json — Mode Configuration

Location: `vendor/claude-mem-config/modes/aiox.json`

Key fields:

```jsonc
{
  "id": "aiox",
  "context_injection": {
    // Which observation types to load at SessionStart
    "include_types": [
      "story_progress",
      "story_blocked",
      "architecture_decision",
      "tech_stack_choice",
      "qa_finding",
      "constitution_violation",
      "prd_update",
      "api_contract"
    ],
    // Maximum number of observations to inject per session
    "max_observations": 60
  }
}
```

To add a new observation type to the session-start injection, add its `id` to `include_types` in `aiox.json`.

### Recommended `.env` for the Project

Create a `.env` file at the repository root (already in `.gitignore`):

```bash
# claude-mem AIOX integration
CLAUDE_MEM_MODE=aiox
CLAUDE_MEM_LOG_LEVEL=info
```

Load it in your shell:

```bash
source .env
# or use direnv: echo "dotenv" >> .envrc && direnv allow
```

---

## 9. Updating claude-mem

claude-mem lives as a Git submodule at `vendor/claude-mem`. To pull the latest version:

### Pull Latest Upstream

```bash
# Navigate to the submodule
cd vendor/claude-mem

# Fetch and merge latest from the upstream remote
git fetch origin
git checkout main
git pull origin main

# Return to the repository root and commit the submodule update
cd ../..
git add vendor/claude-mem
git commit -m "chore: update claude-mem submodule to latest"
```

> ⚠️ Only @devops may `git push`. After updating the submodule, hand off to @devops for the push.

### Re-run Install After an Update

After pulling a new version, re-run the installer to apply any hook or MCP server changes:

```bash
npx claude-mem install
```

Check the release notes in `vendor/claude-mem/CHANGELOG.md` before updating — breaking changes to observation schemas or hook behaviour will be documented there.

### Pin to a Specific Version

If a new release introduces breaking changes, pin to a known-good tag:

```bash
cd vendor/claude-mem
git checkout v1.4.2   # replace with desired tag
cd ../..
git add vendor/claude-mem
git commit -m "chore: pin claude-mem to v1.4.2"
```

---

## 10. Troubleshooting

### Memory context not appearing at session start

**Symptom:** No `## AIOX Memory Context` header in the first Claude response.

**Checks:**
1. Confirm `CLAUDE_MEM_MODE=aiox` is set: `echo $CLAUDE_MEM_MODE`
2. Confirm hooks are registered: `npx claude-mem status`
3. Confirm the MCP server is running: check `~/.claude/claude_desktop_config.json` for a `claude-mem` entry
4. Re-run `npx claude-mem install` if hooks are missing

---

### Observations not being written

**Symptom:** `timeline` or `search` returns no results despite active sessions.

**Checks:**
1. Confirm the `PostToolUse` hook is registered: `npx claude-mem status`
2. Check the log for Haiku compression errors: `CLAUDE_MEM_LOG_LEVEL=debug claude`
3. Confirm the SQLite DB path is writable: `ls -la ~/.claude-mem/`
4. Check API key availability for the Haiku background model

---

### Wrong observation types appearing in session context

**Symptom:** Irrelevant observations (e.g., `deployment` records) are flooding the session-start context.

**Fix:** Edit `vendor/claude-mem-config/modes/aiox.json` and remove the unwanted type from `context_injection.include_types`. Commit the change.

---

### ChromaDB vector search returning poor results

**Symptom:** `mem-search` or `search` MCP tool returns unrelated observations.

**Fix:** Rebuild the vector corpus:

```bash
# Inside a Claude Code session
mcp__claude-mem__build_corpus()
# or
/skill:mem-search  # will trigger rebuild if corpus is stale
```

---

### Submodule shows as modified/dirty

**Symptom:** `git status` shows `vendor/claude-mem` as modified even after committing.

**Cause:** The submodule HEAD has drifted from the committed SHA.

**Fix:**
```bash
git submodule update --init vendor/claude-mem
```

---

### `npx claude-mem install` fails

**Symptom:** Install command errors out.

**Checks:**
1. Ensure Node.js ≥ 18 is installed: `node --version`
2. Ensure the submodule is initialised: `git submodule update --init vendor/claude-mem`
3. Check for conflicting claude-mem installations: `npx claude-mem uninstall && npx claude-mem install`
4. Check `vendor/claude-mem/` is not empty — if it is, the submodule was not initialised properly

---

### Constitution violation observations not loading

**Symptom:** `constitution_violation` records are stored but not appearing in session context.

**Cause:** `constitution_violation` is in `include_types` but may be crowded out by the `max_observations: 60` limit if there are many recent observations.

**Fix:** Increase `max_observations` in `aiox.json`, or explicitly query at session start:

```
get_observations(type="constitution_violation")
```

---

*This document is maintained alongside the AIOX-Core framework. For changes to observation types, update both `vendor/claude-mem-config/modes/aiox.json` and the [Per-Agent Memory Patterns](#4-per-agent-memory-patterns) section of this guide.*
