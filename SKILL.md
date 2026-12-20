---
name: bugbounty-content-discovery
description: "Content discovery recon for authorized bug bounty / pentest engagements: tech-stack fingerprinting, source/JS review, robots.txt/sitemap pull, a chained URL-extraction pipeline (waybackurls, gau, katana, arjun, gf, LinkFinder — each tool's output feeding the next), fingerprinting, and ask-first directory/API fuzzing with SecLists. Use this any time the user wants to run recon or reconnaissance on a target, gather information or fingerprint a domain/website, map out a site's tech stack or attack surface, find hidden/unlinked endpoints or pages, enumerate subdomains/URLs/parameters, check robots.txt or a sitemap, pull API endpoints, or start the recon phase of a bug bounty or pentest engagement — even when the user never names a specific tool and just describes what they want to find out about a target."
---

# SKILL: Bug Bounty Content Discovery

## Metadata
- **Skill Name**: bugbounty-content-discovery
- **Folder**: bugbounty-content-discovery
- **Source**: Built from the user's own recon workflow and tool commands (this conversation)

## Description
Content discovery is the recon phase that maps out everything a target exposes — tech stack, source code, hidden files, historical URLs, live endpoints, parameters, and (optionally) unlinked paths found by fuzzing. This skill runs that phase end to end, tool by tool, chaining each tool's output into the next, and writes every tool's raw output to its own file so findings can be reviewed in isolation. Use for web application bug bounty and authorized pentest engagements only.

## Trigger Phrases
Use this skill whenever the conversation involves any of the below — most users describe the *goal*, not the tool names, so trigger on intent phrasing just as readily as on literal tool mentions:

**Goal/intent phrasing (most common — no tool name needed):**
`do recon on <target>, recon a target, reconnaissance on a domain, gather information about a target/website/domain, fingerprint a website/target, find out what a site is built with/running, map out a target's attack surface, find hidden endpoints/pages/paths, discover subdomains or assets, enumerate urls/endpoints/parameters, find old/forgotten/unlinked pages, check robots.txt or sitemap, find api endpoints, extract endpoints from javascript, find what framework/CMS/server a site uses, look for exposed files or admin panels, start bug bounty recon, pentest recon phase, content discovery, asset discovery, attack surface mapping, tech stack identification`

**Tool/wordlist mentions (also trigger, since users sometimes do name these):**
`gau, waybackurls, katana, arjun, gf patterns, LinkFinder, gobuster, whatweb, Wappalyzer, httpx, anew, SecLists, raft-large-directories, directory fuzzing, dir busting, parameter discovery, parameter fuzzing`

If the user names a target domain alongside words like "check", "look into", "investigate", "what can you find on", or "start testing", treat that as recon intent too, even with no tool or technical term in the sentence.

## Instructions for Claude

When this skill is active:
1. Load and apply the full methodology below as your operational checklist.
2. **Never skip the Scope & Authorization Gate** — every new target gets its own scope check, even mid-conversation, even if the user seems in a hurry.
3. Follow steps in order unless the user specifies otherwise.
4. Run `scripts/check_tools.sh` before any tool step — it checks and installs whatever's missing, and failures there determine what gets skipped later (never silently skip without saying why).
5. Write one output file per tool/step — never merge raw tool output into a single blob, the user reviews each file individually.
6. **Always ask again, separately, before fuzzing** (Step 7) even after scope was confirmed in Step 0 — fuzzing is noisy and can slow down or degrade the target.
7. Track which steps have been completed and suggest next steps based on findings.

---

## Full Methodology

# Content Discovery for Bug Bounty / Pentest Recon

## Shortcut

- Confirm scope and written authorization for the exact target before anything else.
- Check and install the toolchain (`scripts/check_tools.sh`); check/fetch the fuzzing wordlists separately (`scripts/check_wordlists.sh`), later, only once fuzzing is approved.
- Fingerprint the tech stack and review the client-side source/JS for how the frontend talks to the backend.
- Pull `robots.txt` and any sitemap directly.
- Run the chained URL-extraction pipeline: wayback + gau build the historical/base corpus → httpx confirms what's alive → katana extends it with a live crawl → arjun digs into parameters on the best candidates → gf classifies the corpus by vuln class → LinkFinder adds what only lives in JS.
- Run a fingerprinting cross-check pass (whatweb + curl headers).
- Ask — again — before running directory/API fuzzing, since it's the one step that can visibly load the target.
- Summarize all findings with pointers to each per-tool output file.

## Mechanisms

Content discovery exists because most of what a web application actually exposes is never visible from its rendered homepage. A target's real attack surface — admin panels, old API versions, debug endpoints, deprecated features still wired up on the backend, parameters a frontend form never mentions — usually only surfaces through indirect signals: historical crawl data, the site's own JavaScript, directories nobody linked to, and files search engines were told to ignore.

```mermaid
flowchart TD
    A[Content Discovery Goal] --> B[Tech Stack Fingerprinting]
    A --> C[Historical / Archived URLs]
    A --> D[Live Crawl Surface]
    A --> E[Client-Side JS Endpoints]
    A --> F[Unlinked Paths]

    B -->|"Reveals"| B1[Framework / CMS / Server]
    C -->|"Reveals"| C1[Old API versions, deprecated pages]
    D -->|"Reveals"| D1[Currently linked pages and forms]
    E -->|"Reveals"| E1[API base URLs, hidden routes]
    F -->|"Reveals"| F1[Admin panels, backups, staging paths]
```

Each signal source has a blind spot the others cover: wayback/gau surface what *used* to be linked, a live crawler (katana) surfaces what *is* linked right now, JS parsing (LinkFinder) surfaces what the client calls but never links to as an `<a href>`, and directory fuzzing surfaces what was never linked anywhere at all. Chaining these together — feeding one tool's output into the next as a shared, growing corpus — produces a far more complete picture than running any one tool in isolation.

```mermaid
flowchart TD
    A(["START"]) --> S0["STEP 0: Scope & Authorization Gate<br/>Ask target<br/>Confirm written authorization<br/>Note exclusions"]

    S0 --> G{"Authorization confirmed?"}
    G -- No --> X(["STOP"])
    G -- Yes --> S1["STEP 1: check_tools.sh<br/>Checks/installs every tool below"]

    S1 --> S2["STEP 2: Tech Stack Fingerprinting"]
    S2 --> TS2["Tools: Wappalyzer, curl (headers + HTML)"]
    TS2 --> O2[("01_tech_stack.txt")]

    O2 --> S3["STEP 3: Source & Client ↔ Backend Review"]
    S3 --> TS3["Tools: curl (HTML + linked JS)<br/>manual grep for fetch/axios/XHR/API calls"]
    TS3 --> O3[("02_source_review.txt")]

    O3 --> S4["STEP 4: robots.txt + sitemap"]
    S4 --> TS4["Tools: curl (direct requests)"]
    TS4 --> O4[("03_robots_sitemap.txt")]

    O4 --> S5["STEP 5: URL Extraction Pipeline<br/>(full tool chain — see detailed diagram below)"]
    S5 --> TS5a["waybackurls → anew → httpx"] --> O5a[("04a_live_wayback.txt")]
    S5 --> TS5b["gau"] --> O5b[("04b_gau_all.txt")]
    S5 --> TS5c["katana"] --> O5c[("04c_katana_endpoints.txt")]
    S5 --> TS5d["arjun"] --> O5d[("04d_arjun_*.json")]
    S5 --> TS5e["gf (xss/sqli/ssrf/lfi/rce/...)"] --> O5e[("04e_gf_*.txt")]
    S5 --> TS5f["LinkFinder"] --> O5f[("04f_linkfinder.txt")]

    O5a --> S6
    O5b --> S6
    O5c --> S6
    O5d --> S6
    O5e --> S6
    O5f --> S6["STEP 6: Fingerprinting Pass"]
    S6 --> TS6["Tools: whatweb, curl (header cross-check)"]
    TS6 --> O6[("05_whatweb.txt")]

    O6 --> G7{"STEP 7: ASK FIRST<br/>Permission for directory/API fuzzing?"}
    G7 -- No --> STOP7["Skip fuzzing"]
    G7 -- Yes --> F["Directory / API Fuzzing"]
    F --> TF["Tools: gobuster<br/>Wordlists: raft-large-directories.txt, api-endpoints.txt<br/>Rate-limited"]

    TF --> O7A[("06_dir_fuzz.txt")]
    TF --> O7B[("06_api_fuzz.txt")]

    STOP7 --> S8
    O7A --> S8["STEP 8: Summary<br/>Pointers to every output file<br/>No raw data re-pasted"]
    O7B --> S8

    S8 --> O8[("07_summary.md")]
    O8 --> END(["END"])

    classDef gate fill:#fff0cc,stroke:#b7791f,color:#553500
    classDef output fill:#e3f2fd,stroke:#2471a3,color:#123b5a
    classDef process fill:#e9f5e9,stroke:#39834a,color:#174d25
    classDef tool fill:#f3e8fd,stroke:#8e44ad,color:#3d1f4d
    classDef stop fill:#fce4e4,stroke:#c0392b,color:#761b18

    class S0,G,G7 gate
    class O2,O3,O4,O5a,O5b,O5c,O5d,O5e,O5f,O6,O7A,O7B,O8 output
    class S1,S2,S3,S4,S5,S6,F,S8 process
    class TS2,TS3,TS4,TS5a,TS5b,TS5c,TS5d,TS5e,TS5f,TS6,TF tool
    class X stop
```

Every tool node above (purple) sits directly under the step that actually
runs it — Step 1 only installs them, it never runs them itself. Step 5
fans out into all six URL-extraction tools because that's where the real
chaining between them happens; see the dedicated pipeline diagram further
down for the exact order they feed into each other (`urls.txt` as the
shared hub that `katana`, `gf`, and `arjun` all draw from).

## Hunt

### Step 0 — Scope and Authorization Gate (always, before anything else)

Ask the user, in one question or a short set of them:

1. What is the exact target (root domain, and any specific subdomains) they want recon run against?
2. Is this an active, authorized bug bounty program or pentest engagement? Ask them to confirm they have written authorization (a program page on HackerOne/Bugcrowd/Intigriti, or a signed scope letter) — not just that they "think it's fine."
3. Are there any explicitly out-of-scope subdomains, paths, or asset types (per the program's scope page) that must be excluded?

Do not run anything until the user answers. If the target looks like it could be a third party's production system with no stated authorization (e.g. a bank, a government site, or anything the user hasn't named a program for), ask directly before proceeding rather than assuming it's fine. Write the confirmed scope to `00_scope.md` in the output directory so it's on record for this run.

Pick (or ask for) an output directory for this run, e.g. `./recon-<target>-<date>/`. Every step below writes into it.

### Step 1 — Check and Install Tools

Run `scripts/check_tools.sh` before anything else. It checks whether each tool this skill uses is installed, and if not, installs the current version: `go install ...@latest` for Go tools (`gau`, `waybackurls`, `katana`, `gf`, `gobuster`, `anew`, `httpx`), `pip`/`gem` for Python/Ruby tools (`arjun`, `whatweb`), and a `git clone` for `LinkFinder`. If the Go toolchain itself isn't present, the script installs Go first (a user-local install under `~/.local/go-sdk`, no sudo needed) rather than just skipping every Go-based tool — only after that install genuinely fails does it fall back to marking those tools skipped. Read its output before continuing — if anything still fails to install, tell the user which step will be skipped and why, rather than silently skipping it.

This script only handles programs, not data files — the two fuzzing wordlists are checked and fetched separately by `scripts/check_wordlists.sh`, later, only once the user approves fuzzing in Step 7. Don't run that script here; it isn't needed yet and a recon run that never reaches Step 7 shouldn't touch it at all.

### Step 2 — Tech Stack Fingerprinting

Identify what the target is built with (frontend framework, backend language/server, CDN, CMS):

- Prefer a Wappalyzer-equivalent CLI if `check_tools.sh` installed one (`wappalyzer` via npm, or `python-Wappalyzer`).
- Always also pull headers directly: `curl -sI https://<target>` and `curl -s https://<target>` — look at `Server`, `X-Powered-By`, cookies, and meta-generator tags in the HTML as a fallback/cross-check.

Save combined findings to `01_tech_stack.txt`.

### Step 3 — Source and Client ↔ Backend Communication Review

Claude can't open browser DevTools interactively, so do the practical equivalent with curl:

1. `curl -s https://<target>` — save the raw HTML.
2. Extract every `<script src=...>` and inline `<script>` block.
3. Fetch each linked JS file with curl.
4. Read through the JS for `fetch(`, `axios`, `XMLHttpRequest`, `.ajax(`, GraphQL operation names, websocket URLs, and hardcoded API base URLs — this is how the client actually talks to the backend.

Save the HTML, the list of JS files found, and the interesting fetch/API patterns you spotted (with file:line context) to `02_source_review.txt`. (Step 5's LinkFinder pass subsumes most of this — treat this manual read-through as a spot-check against that file, not duplicate work.)

### Step 4 — robots.txt and Sitemap

Hit these directly, don't guess:

- `curl -s https://<target>/robots.txt`
- If robots.txt references a sitemap, or `https://<target>/sitemap.xml` exists, fetch it too.

Save both raw files plus a short list of anything interesting (disallowed paths often point at admin panels, staging paths, or old features) to `03_robots_sitemap.txt`.

## Chaining and Escalation

### Step 5 — URL Extraction Pipeline (chained, one output file per tool)

Each tool gets its own output file — the user reviews them separately — but the tools are chained so each one's output feeds and sharpens the next, rather than running six disconnected scans. Put `<target>` into `domains.txt` / `targets.txt` as needed (one host per line; `--subs` / `anew` style flags mean subdomains are welcome in that file).

```mermaid
flowchart TD
    D["domains.txt"] --> WB["waybackurls"] --> AN["anew wayback.txt"] --> HX["httpx -mc 200,301,302,403"]
    HX --> LW[("04a_live_wayback.txt")]

    TG["targets.txt"] --> GAU["gau --subs --blacklist ... --retries 5 --timeout 60"]
    GAU --> GA[("04b_gau_all.txt")]

    LW --> URLS(["urls.txt<br/>combined, deduped, live-checked corpus"])
    GA --> URLS

    URLS --> KAT["katana -list urls.txt -jc -kf all -d 4 -c 30"]
    URLS --> GF["gf xss / sqli / ssrf / lfi / rce / ..."]
    URLS --> ARJ["arjun -m GET,POST -t 15 --stable<br/>(best candidate endpoints only)"]

    KAT --> KE[("04c_katana_endpoints.txt")]
    GF --> GFO[("04e_gf_&lt;pattern&gt;.txt")]
    ARJ --> ARO[("04d_arjun_&lt;slug&gt;.json")]

    KE -.->|"fresh live endpoints can justify one more pass"| URLS

    TGT["https://&lt;target&gt;"] --> LF["LinkFinder -d, regex-filtered"]
    LF --> LFO[("04f_linkfinder.txt")]

    classDef output fill:#e3f2fd,stroke:#2471a3,color:#123b5a
    classDef process fill:#e9f5e9,stroke:#39834a,color:#174d25
    classDef hub fill:#fff0cc,stroke:#b7791f,color:#553500
    class LW,GA,KE,GFO,ARO,LFO output
    class WB,AN,HX,GAU,KAT,GF,ARJ,LF process
    class URLS hub
```

Run them in this order — each command is the most efficient known form for that tool, and later tools consume earlier tools' output:

1. **Wayback → dedupe → confirm alive** (`check_tools.sh` installs `anew` and `httpx` alongside the rest):
   ```
   cat domains.txt | waybackurls | anew wayback.txt | httpx -silent -mc 200,301,302,403 -o 04a_live_wayback.txt
   ```
2. **gau**, run in parallel with step 1 (independent source, not dependent on its output):
   ```
   cat targets.txt | gau --subs --blacklist ttf,woff,woff2,svg,png,jpg,jpeg,gif,css,ico --retries 5 --timeout 60 -o 04b_gau_all.txt
   ```
3. **Combine** `04a_live_wayback.txt` and `04b_gau_all.txt` into `urls.txt` (`cat 04a_live_wayback.txt 04b_gau_all.txt | sort -u > urls.txt`) — this combined, deduped, live-checked list is what feeds `katana`'s seed list, `gf`, and informs which endpoints `arjun` targets.
4. **katana**, crawling from that seed list to extend it with freshly discovered live endpoints:
   ```
   katana -list urls.txt -jc -kf all -d 4 -c 30 -fs rdn -ef css,woff,woff2,png,jpg,svg -o 04c_katana_endpoints.txt
   ```
5. **arjun**, targeted at the most promising live endpoints surfaced by steps 1–4 (not the entire URL list — that's slow and noisy on its own; pick the ones that look like forms, APIs, or search/filter endpoints):
   ```
   arjun -u https://<endpoint> -m GET,POST -t 15 --stable -oJ 04d_arjun_results.json
   ```
   Run once per selected endpoint, naming each output file `04d_arjun_<endpoint-slug>.json`.
6. **gf**, run against the same combined `urls.txt`, once per pattern category so each class of finding stays in its own file:
   ```
   cat urls.txt | gf xss  > 04e_gf_xss.txt
   cat urls.txt | gf sqli > 04e_gf_sqli.txt
   cat urls.txt | gf ssrf > 04e_gf_ssrf.txt
   cat urls.txt | gf lfi  > 04e_gf_lfi.txt
   cat urls.txt | gf rce  > 04e_gf_rce.txt
   ```
   Run any other installed `gf` patterns (idor, redirect, ssti, etc.) the same way — whatever `~/.gf` has available.
7. **LinkFinder**, against the live target directly (it fetches and parses the page's JS itself), filtered to the endpoint shapes that matter most for recon — API paths, versioned routes, admin/internal paths, and any absolute URL:
   ```
   python3 linkfinder.py -i https://<target> -d -r '^(?:/api/|/v[0-9]+/|/admin|/internal|https?://)' -o cli | sort -u > 04f_linkfinder.txt
   ```
   `-d` makes LinkFinder follow and parse linked JS files too, not just inline scripts.

A fresh `katana` crawl often turns up live endpoints that never appeared in historical URL sources — if it does, it's worth one more pass of those new URLs through `gf` before moving on.

### Step 6 — Fingerprinting Pass

- `whatweb <target>` (installed by `check_tools.sh`) → `05_whatweb.txt`
- `curl -s -D - https://<target> -o /dev/null` for a clean header dump as a cross-check → append to the same file.

### Step 7 — Directory and API Fuzzing (ask first, every time)

Fuzzing sends a large volume of requests and can noticeably slow down or even degrade the target — many programs explicitly restrict or forbid it. **Always ask the user before running this step, even if they already confirmed general scope in Step 0:**

> "I'm ready to run directory/API fuzzing with gobuster against `<target>`. This sends a high volume of requests and can slow the target down. Is fuzzing allowed under this program's scope, and do you want me to proceed?"

If they say no, or the program scope rules it out, stop here and tell the user the recon report is complete without a fuzzing pass.

If they say yes, **before running anything**, confirm both wordlists this skill expects actually exist on disk using `scripts/check_wordlists.sh` — don't assume `check_tools.sh` already cached them, since the environment may have changed since then, and don't assume they only live under `assets/`: the user may already have SecLists installed somewhere else entirely. This is a separate script from `check_tools.sh` on purpose: that one installs *programs*, this one locates and fetches *data files*, and the two shouldn't run on the same trigger — this one only runs once fuzzing is approved.

Run it in stages, so the user stays in control of each decision rather than the script deciding anything on its own:

1. **Plain search** (no elevated access, no downloads):
   ```
   bash scripts/check_wordlists.sh
   ```
   This searches the whole machine from `/` for each wordlist by name. A machine-wide search will usually hit some directories the current user can't read (system/other-user directories) — the script silently skips those, which is normal and not a sign the search failed. It reports `FOUND: <path>` or `NOT_FOUND` for each wordlist.

2. **If either comes back `NOT_FOUND`**, that can mean the file genuinely exists but sits somewhere that needs elevated access to even look into (common with package-installed SecLists paths under `/opt` or `/usr/local` owned by root). Ask the user plainly: "The search came back empty for `<wordlist>` — this can happen if it's in a location I can't read without elevated access. Can I re-run the search with sudo?" Only if they say yes:
   ```
   bash scripts/check_wordlists.sh --allow-sudo
   ```
   Never run this on your own, and don't assume `NOT_FOUND` automatically means sudo is needed — it usually just means the file isn't on the machine at all.

3. **If still `NOT_FOUND`** (with or without an approved sudo search), do not silently substitute gobuster's built-in default list. Tell the user which specific wordlist is missing (`raft-large-directories.txt` and/or `api-endpoints.txt`) and ask them directly: download/install that specific SecLists wordlist now, or point to a different wordlist path they already have for that purpose. Only if they say to download it:
   ```
   bash scripts/check_wordlists.sh --download
   ```
   This fetches the current SecLists copy into the skill's `assets/` folder. Only fall back to a generic default wordlist if the user explicitly says to use one instead of this — never pick that substitution on your own, since a generic list changes what the fuzzing pass actually covers.

Once both wordlist paths are confirmed, run two separate passes, keeping the outputs in separate files so the user can review directory hits and API hits independently:

1. **Directory fuzzing** — using the confirmed path for `raft-large-directories.txt`:
   ```
   gobuster dir -u https://<target> -w <confirmed-path-to-raft-large-directories.txt> -t 20 -o 06_dir_fuzz.txt
   ```
2. **API endpoint fuzzing** — using the confirmed path for `api-endpoints.txt`:
   ```
   gobuster dir -u https://<target> -w <confirmed-path-to-api-endpoints.txt> -t 20 -o 06_api_fuzz.txt
   ```

Use reasonable rate-limiting flags (`-t 20` or lower, add `--delay` if the user says the program asks for a slow pace) rather than gobuster's unthrottled defaults, since the whole point of asking first is to not hammer the target.

## Bypass Techniques (noise and rate-limit avoidance)

These aren't about defeating a WAF — they're about keeping this recon phase from looking like (or acting like) an attack, since a lot of the techniques above can generate a visible spike in traffic:

- **Throttle everything that touches the live target repeatedly**: `httpx`, `katana`, and especially `gobuster` support concurrency/rate flags (`-c`, `-t`, `--delay`) — keep these conservative by default and only raise them if the user explicitly says the program allows faster scanning.
- **Prefer passive sources first**: `waybackurls` and `gau` hit third-party archives, not the target itself — always run these before anything that sends requests directly to the target, so the live-request budget is spent on `urls.txt` candidates that already look promising.
- **Respect `robots.txt` disallow entries during fuzzing**, even though they're not binding — a disallowed path found in Step 4 is still worth noting as interesting, but hammering it during Step 7 fuzzing is unnecessary when it's already been found by inspection.
- **Never re-run the full pipeline against the same target** in the same session without being asked — repeating Steps 5–7 multiplies the request volume for no new signal.

## Methodologies

### Tools

#### Core Pipeline Tools
- **waybackurls** — pulls URLs seen by the Wayback Machine
- **gau** — aggregates URLs from multiple historical sources (Wayback, Common Crawl, AlienVault OTX, URLScan)
- **anew** — appends only new/unseen lines, used to dedupe across tool runs
- **httpx** — fast HTTP probe to confirm which discovered URLs are actually live
- **katana** — live, JS-aware crawler for the current site
- **arjun** — HTTP parameter discovery
- **gf** — grep-style pattern matching of URL lists against known vuln-class shapes (xss, sqli, ssrf, lfi, rce, etc.)
- **LinkFinder** — extracts endpoints embedded in JavaScript
- **whatweb** / **Wappalyzer** — tech stack and fingerprint detection
- **gobuster** — directory/file/API brute-force against a wordlist

#### Setup
- `scripts/check_tools.sh` installs/updates every tool above (programs only).
- `scripts/check_wordlists.sh` locates or fetches the two SecLists wordlists used in Step 7 (`raft-large-directories.txt`, `api-endpoints.txt`) — a separate script because it deals with data files, not programs, and runs on a different trigger (only once fuzzing is approved, not during Step 1).

### Testing Methodology (summary)

```mermaid
flowchart TD
    A[Content Discovery Methodology] --> B[Scope & Authorization]
    B --> C[Tool Readiness Check]
    C --> D[Passive Recon: wayback / gau]
    D --> E[Confirm Live: httpx]
    E --> F[Active Crawl: katana]
    F --> G[Parameter & Pattern Analysis: arjun / gf]
    G --> H[JS Endpoint Extraction: LinkFinder]
    H --> I{Fuzzing approved?}
    I -- No --> J[Finalize Summary]
    I -- Yes --> K[gobuster dir + api wordlists]
    K --> J
```

#### Basic Process
1. **Scope first**: confirm target and written authorization before any network activity.
2. **Tooling**: verify/install the full toolchain so no step silently fails later.
3. **Passive before active**: wayback/gau before anything that hits the live target repeatedly.
4. **Live confirmation**: httpx filters the historical corpus down to what's actually reachable now.
5. **Crawl and classify**: katana extends the live corpus; gf classifies it by vuln-class shape; arjun probes parameters on the best candidates.
6. **JS as its own source**: LinkFinder catches endpoints that never appear as a clickable link.
7. **Fuzz only with explicit, repeated consent.**
8. **Summarize with pointers**, not re-pasted raw data.

## Output and Reporting Recommendations

- Keep every tool's raw output in its own file (see the per-step filenames above) — never merge them, so findings can be diffed and reviewed tool by tool.
- Write `00_scope.md` at the start of the run recording exactly what was confirmed in Step 0 (target, authorization basis, exclusions) — this is the audit trail for the whole engagement.
- Close with `07_summary.md`: confirmed tech stack, URL counts per tool, interesting JS-derived endpoints, robots.txt/sitemap highlights, and (if run) fuzzing hits — each entry pointing at its specific output file rather than repeating the data inline.
- Flag anything that looks immediately sensitive (exposed `.git`, backup files, admin panels, internal-only hostnames) at the top of the summary rather than burying it in a file list.
