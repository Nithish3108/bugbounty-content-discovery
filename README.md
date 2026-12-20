# Bug Bounty Content Discovery (AI Agent Skill)

A general-purpose **AI agent skill** for the **content-discovery phase** of
web recon on authorized bug bounty / pentest engagements. It's a
self-contained methodology (`SKILL.md`) plus two helper shell scripts that
any AI agent can pick up and run. It chains together the standard recon
toolkit — `waybackurls`, `gau`, `katana`, `arjun`, `gf`, `LinkFinder`,
`whatweb`, and `gobuster` — so each tool's output feeds and sharpens the
next, instead of running six disconnected scans and leaving you to stitch
the results together yourself.

**Works with any AI agent that can read instructions and run shell
commands**, or a human following the steps manually. `SKILL.md` is written
as plain methodology — trigger phrases, numbered steps, exact commands, and
Mermaid diagrams — so any agent can be pointed at it and told to follow it
for recon.

> ⚠️ **For authorized testing only.** This skill is built around active
> reconnaissance against a live target. It will not run anything until
> scope and written authorization are confirmed, and it will not run
> directory/API fuzzing without asking separately, every time, since
> fuzzing generates real load against the target.

## How it works

A condensed, phase-level view — not a repeat of `SKILL.md`'s step-by-step
diagram, just the shape of the whole skill at a glance:

```mermaid
flowchart LR
    U["User / Agent request:<br/>'do recon on a target'"] --> GATE{{"Scope +<br/>written authorization<br/>confirmed?"}}
    GATE -- "no" --> STOP(["Nothing runs"])
    GATE -- "yes" --> SETUP["Setup<br/>(install tools,<br/>Go included)"]

    SETUP --> RECON["Passive recon<br/>(tech stack, source/JS,<br/>robots.txt, sitemap)"]
    RECON --> PIPE["Chained URL pipeline<br/>(historical → live →<br/>params → patterns → JS)"]
    PIPE --> FINGERPRINT["Fingerprint<br/>cross-check"]

    FINGERPRINT --> ASK{{"Fuzzing<br/>approved?"}}
    ASK -- "no" --> REPORT
    ASK -- "yes" --> WORDLISTS["Locate / fetch<br/>wordlists"] --> FUZZ["Directory + API<br/>fuzzing (rate-limited)"]
    FUZZ --> REPORT

    REPORT["Summary report<br/>(pointers to every<br/>per-tool output file)"]

    style GATE fill:#fff0cc,stroke:#b7791f,color:#553500
    style ASK fill:#fff0cc,stroke:#b7791f,color:#553500
    style STOP fill:#fce4e4,stroke:#c0392b,color:#761b18
    style SETUP fill:#e9f5e9,stroke:#39834a,color:#174d25
    style RECON fill:#e9f5e9,stroke:#39834a,color:#174d25
    style PIPE fill:#e9f5e9,stroke:#39834a,color:#174d25
    style FINGERPRINT fill:#e9f5e9,stroke:#39834a,color:#174d25
    style WORDLISTS fill:#f3e8fd,stroke:#8e44ad,color:#3d1f4d
    style FUZZ fill:#f3e8fd,stroke:#8e44ad,color:#3d1f4d
    style REPORT fill:#e3f2fd,stroke:#2471a3,color:#123b5a
```

Two decision points gate everything: nothing runs without confirmed scope
and authorization, and fuzzing (the only step that meaningfully loads the
target) only runs with a separate, explicit yes. Everything else is a
straight pipeline of passive → active recon feeding one growing corpus of
findings.

For the exact per-step commands, the full per-tool breakdown, and the
detailed Step 5 tool-chaining diagram, see [`SKILL.md`](./SKILL.md) — both
render automatically on GitHub.

## What it does

1. **Scope & authorization gate** — asks for the exact target, confirms
   written authorization (a bug bounty program page or signed scope
   letter), and records any out-of-scope exclusions before touching the
   network.
2. **Tool check/install** — verifies every tool in the pipeline is
   installed and installs whatever's missing (current versions).
3. **Tech stack fingerprinting** — Wappalyzer-style detection plus
   curl/header cross-checks.
4. **Source & client↔backend review** — pulls the page HTML and linked
   JS, greps for `fetch`/`axios`/`XHR`/API call patterns.
5. **robots.txt + sitemap** — pulled directly, flagged for anything
   interesting (disallowed paths often point at admin/staging areas).
6. **Chained URL-extraction pipeline**:
   `waybackurls → anew → httpx` and `gau` build a deduped, live-checked
   URL corpus → `katana` extends it with a live crawl → `arjun` probes
   parameters on the best candidates → `gf` classifies the corpus by
   vuln-class shape (xss/sqli/ssrf/lfi/rce/...) → `LinkFinder` adds
   endpoints that only live in JavaScript.
7. **Fingerprinting pass** — `whatweb` + a curl header cross-check.
8. **Directory/API fuzzing** — *always asks first*, separately from the
   Step 1 scope gate, since fuzzing can visibly load the target. Uses
   two dedicated SecLists wordlists (one for directories, one for API
   paths), located or fetched by a dedicated script.
9. **Summary** — one file pointing at every per-tool output file, rather
   than re-pasting raw data.

Every step writes its own output file (`01_tech_stack.txt`,
`02_source_review.txt`, `04a_live_wayback.txt`, `04e_gf_xss.txt`, etc.) so
findings can be reviewed and diffed tool-by-tool instead of wading through
one giant merged dump.

See [`SKILL.md`](./SKILL.md) for the full methodology, including Mermaid
flowcharts of the overall workflow and the Step 5 tool chain (these render
automatically when viewing this file on GitHub).

## Structure

```
bugbounty-content-discovery/
├── README.md
├── SKILL.md                   # full methodology, trigger phrases, diagrams
└── scripts/
    ├── check_tools.sh         # installs/updates every tool (programs)
    └── check_wordlists.sh     # locates/fetches the two fuzzing wordlists (data files)
```

The two scripts are kept separate on purpose and run at different points:

| Script | Handles | Runs when |
|---|---|---|
| `check_tools.sh` | Programs: `gau`, `waybackurls`, `katana`, `arjun`, `gf`, `gobuster`, `anew`, `httpx`, `whatweb`, `LinkFinder`, Wappalyzer | Always, once, at the very start (Step 1) |
| `check_wordlists.sh` | Data files: `raft-large-directories.txt`, `api-endpoints.txt` | Only in Step 7, only after fuzzing is explicitly approved — in stages (plain search → `--allow-sudo` → `--download`, each one gated on the user saying yes) |

## Using it

This is a methodology + scripts, not a standalone CLI tool — any agent (or
you, manually) follows `SKILL.md` step by step and runs the bundled scripts
along the way.

**With any AI agent that supports loadable skills/instructions:**
1. Clone this repo (or download it as a `.skill`/`.zip`, if your platform
   uses that packaging).
2. Add it wherever your agent platform manages skills, **or** keep it in a
   repo the agent has access to and point it at `SKILL.md` directly.
3. Ask for recon on a target — the trigger phrases in `SKILL.md` cover
   natural-language requests like "do recon on `<target>`", "fingerprint
   this site", "find hidden endpoints", as well as direct tool mentions.

**With any agent that just takes plain instructions (no skill-loading
system):**
1. Clone this repo.
2. Paste or attach `SKILL.md` as the agent's instructions/system context for
   the task, or just tell the agent: "follow the steps in `SKILL.md` in this
   repo for recon on `<target>`."
3. Make sure the agent actually has shell access — it needs to run
   `scripts/check_tools.sh`, the recon commands in Step 5, and (if
   approved) `scripts/check_wordlists.sh` and `gobuster` in Step 7.

**Manually, as a human:**
`SKILL.md`'s "Hunt" and "Chaining and Escalation" sections are just an
ordered checklist with exact commands — you can run it yourself without any
agent at all, using it as a recon runbook.

## Requirements

The environment running this skill needs:
- `bash`, `curl`, `git`
- A Go toolchain (for `gau`, `waybackurls`, `katana`, `gf`, `gobuster`,
  `anew`, `httpx`) — if Go isn't present, `check_tools.sh` installs it
  itself first (a user-local install, no sudo needed) and then installs
  the Go-based tools; those are only marked skipped if that Go install
  itself genuinely fails (e.g. no network access)
- `pip`/`python3` (for `arjun`, `LinkFinder`)
- `gem`/Ruby (for `whatweb`) — optional, curl-based fingerprinting still
  covers this if missing
- `npm` (for a Wappalyzer CLI) — optional, curl/header checks cover this
  as a fallback
- Network access to the target and to GitHub (for tool installs and
  wordlist downloads)

`check_tools.sh` reports what installed successfully and what didn't, so
missing dependencies are surfaced rather than silently skipped.

## Responsible use

- Only run this against targets you are explicitly authorized to test —
  an active bug bounty program with you in scope, or a signed pentest
  engagement letter.
- Directory/API fuzzing (Step 7) is opt-in and asked for separately every
  time, because it generates meaningfully more traffic than the rest of
  the pipeline and some programs explicitly restrict or forbid it.
- This skill does not perform exploitation — it maps attack surface
  (URLs, parameters, tech stack, endpoints). What you do with the
  findings is your responsibility and subject to the program's rules of
  engagement.

