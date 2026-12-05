# Exploratory testing: messcript, 2026-12-05

## Scope and setup

Exercised public CLI at `main` commit `8736c03`, version 0.1.22, Node/npm from locked `npm ci`, `npm run build`. All fixtures/reports in scratch `mktemp -d "$TMPDIR/et.XXXXXX"`. No services/browsers/containers. No temp files written outside scratch. Expectations from `docs/usage.md`, `docs/reports.md`, `docs/rules.md`. [Replay script](evidence/2026-12-05-replay.sh) passed twice fresh; run from repo root after `npm ci && npm run build` (needs Bash, Python 3).

## Journeys

### 1. Select findings for a gate (filtering + exit codes)

Goal: gate fails only on wanted findings, errors take precedence.

- `naming` on long-var fixture: 3 findings, exit 2. `--minimum-priority 5` / `--maximum-priority 1`: clean, exit 0. `--minimum-priority 3 --maximum-priority 2`: clean, exit 0 (empty intersection). Invalid/99/abc priority: exit 1 one-line `Error:`.
- `--only LongVariable` narrowed to 1 finding; case-insensitive (`longvariable`, `LONGVARIABLE`); repeated `--only` unions; `--only NoSuchRule` / `--disable NotARule`: exit 1. `--enable` behaves same as `--only` (docs alias); `--disable X --enable X` yields clean.
- Broken file added `ProcessingError`, exit 1 (errors beat findings). `--ignore-errors-on-exit` → 2, `--ignore-violations-on-exit` → 1, both → 0. Report contents unchanged.
- `--suffixes .js` skips `.ts` dir and explicit `.ts` file; `--exclude <abs path>` works, bare `generated`/`src` no-op on absolute input (matches normalized-path semantics; relative scan from parent works).
- Bad input: unknown option/format/ruleset, missing path, extra positional, missing args → exit 1 with one-line error. `--color bogus`/missing value → 1; `--color always` emits ANSI. `--opt=value` forms work; repeated scalar options last-wins. `--version`/`-v` → `messcript 0.1.22`, exit 0.

### 2. Send findings to CI in every format

Goal: same findings + processing errors in all 9 formats, machine formats parseable.

- `text ansi json xml html github gitlab checkstyle sarif` all exit 2, same 3 findings. JSON/XML/Checkstyle parse. Empty dir: exit 0, valid empty JSON/XML/HTML/SARIF/GitLab `[]`.
- Processing error (`broken.js`): JSON `errors[]`, XML `<errors>`, HTML error table, GitHub `::error`, GitLab `ProcessingError` issue, Checkstyle severity `error`, SARIF `executionSuccessful:false` + notification. All exit 1.
- GitLab severity map verified priorities 1–5 → blocker/critical/major/minor/info. Checkstyle warnings, SARIF level warning.
- Escaping: filename `a<b>&.ts` escaped in HTML/XML/Checkstyle; `a,b%c:d.ts` GitHub-escaped `%2C %25 %3A` and SARIF URI-encoded. BOM+CRLF+unicode filename findings at correct column. Sorting path/line/rule holds.
- `--reportfile` overwrites, `--report-file` alias works, stdout empty, unwritable dir/missing parent → exit 1 `EISDIR`/`ENOENT`.
- Suppressed finding: normal runs omit in all formats; `--strict` shows suppressed flag + `[suppressed]`/SARIF `inSource` suppression.

### 3. Tune policy with custom XML

Goal: team thresholds next to code, errors fail gate.

- `naming` + `<exclude ConstantNamingConventions/>` + `LongVariable maximum=50` → clean exit 0. `maximum=10` → message `under 10`. Later CLI ruleset overrides earlier (`naming,team2` vs `team2,naming` both max=10; `naming,,typescript` → max 35).
- `<priority>` 1–5 applied + interacts with `--minimum/--maximum-priority`; 0/6/abc/2.5/3x → exit 1. Case-insensitive refs/properties (`NAMING`, `MAXIMUM`).
- Nested `sub/extra.xml` loads; missing file ref → exit 1. Malformed/empty XML → exit 1 with parser message.
- Unknown **direct** rule (`<rule name=...>`) → exit 1, matches docs "unknown direct rules fail" and tested intent (cli.test.mjs `unknown references warn only in verbose mode while unknown direct rules fail`). Unknown **ref** (`<rule ref=...>`) warns only with `--verbose`, else silent — rejected as bug, tested intent.

## Results

No confirmed bugs, no issues filed. Searched open+closed issues (unknown-rule, silent, verbose, cycles #123 etc.) before filing; nothing duplicated.

Unresolved observations (not confirmed, no grounded promise broken):
- `LongVariable maximum=abc` in XML silently falls back to default 20, no `--verbose` warning, unlike invalid `<priority>` which errors. Docs promise no validation; missing check noted.
- `--version=1` errors `Unknown option: --version` vs `--strict=true` errors `Option does not accept a value` — trivial message inconsistency.
- `--enable` help text "Add loaded rules" understates that it filters like `--only`.

## Limitations

Did not test Homebrew install, Windows, visual HTML rendering, uploading SARIF/GitLab reports, every rule family (naming-focused), or explicitness internals.

## Scratch deviation (remediation)

Deviation: four temporary files were written outside the designated scratch directory — `/tmp/et_scratch_path` (scratch path pointer), `/tmp/readme.patch`, `/tmp/readme-ours.patch`, `/tmp/readme-staged.md` (README index staging). All four removed. Affected checks rerun inside a fresh designated scratch `mktemp -d "$TMPDIR/et.XXXXXX"` (`et.kILw9L`, then `et.3rwsuD`): published replay script now honors `ET_SCRATCH` for its fixture root (`$ET_SCRATCH/replay-root`, path proven in run logs, e.g. `et.3rwsuD/replay-root/src/broken.js`) and passed twice (`ALL PASS`) run as published; README index row + evidence link verified on `main` (`60cb986`). A fifth pointer file `/tmp/et_scratch_path.txt` flagged by review was also removed and the replay rerun again. No other files written outside scratch; fixtures/logs stayed in scratch throughout.
