# AGENTS.md

This file is for coding agents working on Super Light Harness (SLH). It applies to the
whole repository. Humans can use it as a contributor quick reference.

## Read before changing anything

Read in this order:

1. [docs/design-principles.md](docs/design-principles.md) — non-negotiable product and
   engineering rules.
2. [docs/roadmap.md](docs/roadmap.md) — current confirmed step, status, and pending
   decisions.
3. [docs/architecture.md](docs/architecture.md) — layers, allowed dependencies, and the
   import firewall.
4. [docs/ui-design.md](docs/ui-design.md) — Prism / Lightfield design philosophy,
   visual tokens, responsive layouts, components, motion, and acceptance.
5. [docs/conventions.md](docs/conventions.md) — naming, file placement, docs, and tests.
6. [docs/quality.md](docs/quality.md) — checks and quality gates.

`README.md` is the human entry point. Do not duplicate long rules from those docs here;
if a rule changes, update its authoritative document first.

## Current phase and step discipline

- The five original delivery steps are complete; the current plan is Stage C (code development system) in `docs/roadmap.md`.
- The user's unchanging top-level goal is written in `docs/design-principles.md` §0:
  **效率、效能、快速、节省** (efficiency, effectiveness, speed, saving). Effectiveness/
  safety is the floor; never trade required correctness or truth for fewer tokens or
  speed; every add-on must justify its token/call/waiting cost and default off if not
  proven. The consolidated requirement ledger is `docs/requirements-baseline.md`; the
  future architecture (thin core + pluggable capabilities, model profiles, prompt
  assets, budget engine, capability host, storage/security) is
  `docs/target-architecture.md`. These are design baselines, not implementation claims;
  follow the roadmap's confirmation gates before code/dependencies.
- Work on **only** the current step that the user has confirmed. Finish its code, tests,
  and docs, verify, report, then stop and ask for confirmation. Do not start the next
  step “while waiting”.
- **Current phase (2026-12-20): Stage C0 — code-development-system planning
  completed, awaiting explicit user confirmation before C1.** The five original steps
  and Stage B runtime foundation (model profiles, prompt assets, capability
  manifest/switch/ledger skeleton, local JSON settings, Windows DPAPI vault,
  settings dialog, DSH-style timestamps) are implemented. Read `docs/roadmap.md`
  for the sole authoritative Stage C0–C6 plan and exit gates; do not implement C1+
  code tools (read/edit/bash/test/browser/desktop) until the user confirms that
  stage. `docs/methodology.md` is the working method; the four-repo prompt/code
  research is `docs/references/open-source-harness-prompt-and-code-system-research.md`.
- Model/code-phase framing: only cloud `deepseek-v4.1-flash` and local
  `qwen4-35B-A3B` via Strata are the first-phase targets. Runtime `SLH_PROFILE`
  profiles and versioned prompt asset `cloud_strong.v1` now exist; local Qwen
  summary default-on was approved by the user on 2026-12-20 (still `SLH_SUMMARY=0`).
  Both A/B local transfer and cloud v6 gates met; do not treat these as a new
  code-system quality gate. The first-stage product goal is a **code programming
  development system**, with three PC platforms using one bash contract (Windows
  requires MSYS2/Git Bash, fail-closed if absent). C0 research is done; C1 needs
  explicit user approval.
- Night-session authorization (user, 2026-12-20): automatic **local commits** of
  verified milestones are allowed, but **push, creating/moving/deleting tags**
  remain forbidden unless the user explicitly instructs them for the specific
  change. Never rewrite published commits/tags. Current un-pushed local commits
  are normal; don't push them automatically.
- External design reference `https://github.com/IstiN/flutter_agent_harness` is registered
  alongside the runtime `agentic_harness` dependency in `docs/reference-foundations.md`;
  see `docs/references/flutter-agent-harness.md` for the pinned snapshot and notes. It is
  read-only reference, not a dependency: don't vendor/copy its code or import its MCP/
  background/multi-agent/extra-provider features without a new confirmed task.
- The user also asked on 2026-12-20 to consider MCP, ACP, multi-agent, background tasks,
  long-term memory and trajectory as **pluggable future capabilities**: default off,
  lazy/on-demand loading, real switches, per-capability prompt/tool-schema/token budgets,
  no dump into the stable prompt. The proposal is `docs/tasks/pluggable-capabilities.md`.
  ACP is confirmed by the user (2026-12-20) to mean **Agent Communication Protocol**
  (not Agent Client Protocol); its version, A2A migration choice and implementation/
  dependency are still pending. The doc is planning only; current runtime behavior and
  first-phase two-model scope stay unchanged.
- If the user's request conflicts with the design principles, architecture, or scope,
  stop and explain the conflict and tradeoff. Do not silently deviate or invent a
  compromise.
- Keep the current runtime lean: no background agent/subagent, unrestricted
  multi-agent orchestration, MCP/ACP, long-term memory, trajectory storage or unrelated
  dependencies without a newly confirmed step and task/ADR. MCP, ACP, multi-agent,
  background tasks, long-term memory and trajectory are now registered as pluggable
  future candidates (see `docs/tasks/pluggable-capabilities.md`), not approved features;
  semantic cache, model routing, custom inference and speculative abstractions remain
  non-goals. The bounded cloud-only foreground subagent in
  [ADR 0004](docs/decisions/0004-cloud-subagents.md) is still the only implemented
  agent-expansion exception.

## Hard boundaries

These are the highest-priority code constraints. Details and examples are in
`docs/architecture.md`.

- UI and business code must never import `agentic_harness`.
- Only files under `packages/slh_adapters/lib/src/harness/` may import
  `package:agentic_harness/...`. Never expose its types in public APIs, contracts,
  domain models, UI, tests outside the adapter, or app.
- `slh_domain` is pure Dart with no Flutter, IO, database, network, or vendor imports.
- `slh_contracts` depends only on `slh_domain` and contains only the three firewall
  interfaces and their directly required types. Do not add a generic abstraction layer.
- `slh_ui` may depend only on `slh_contracts`, `slh_domain`, `flutter`, `material_ui`,
  `flutter_riverpod`, the pinned pure-Dart syntax engine `highlight_fork` (`1.1.0`,
  used only by `src/workspace/code_highlighter.dart`), and the GFM renderer
  `flutter_markdown_plus 1.1.0` + `markdown 7.4.0` (used only by
  `src/workspace/markdown_content.dart`). It must not create HTTP clients, open
  databases, read secrets, or import adapters/app code. CJK/code fonts are bundled OFL
  assets declared in `slh_ui/pubspec.yaml` (Noto Sans + Noto Sans SC/TC/JP/KR +
  JetBrains Mono), not system font paths or hand-loaded host fonts; keep their license
  texts/notices current.
- `apps/slh_app` is the composition root and platform shell. It selects and injects
  implementations; it contains no business rules and never imports vendor SDKs.
- `slh_adapters` is pure Dart (no Flutter/UI libraries). Keep `agentic_harness` behind
  the harness subdirectory and return SLH's own types.
- Never edit `agentic_harness` source or core loop. Adapt to it; do not fork it in-tree.
- Use `agentic_harness` only for Runner/event stream, ModelClient, the underlying
  ContextManager capabilities, and the bounded cloud foreground `SubagentTool` approved
  by ADR 0004. Do not enable unused heavy features. Local/loopback connections must
  keep subagents disabled; background subagents, handoff and unrestricted tools remain
  out of scope.
- Secrets never enter drift, logs, prompts, fixtures, or commits. API keys currently use
  the Windows DPAPI vault adapter (`apps/slh_app/lib/src/secret_vault.dart`); other
  platforms must report the OS vault as unavailable rather than writing plaintext.
- Token UI must be truthful: distinguish provider-reported usage from local estimates;
  show unknown instead of fake zero. Never fabricate savings or cache hits.

## Supported targets

- Desktop: Windows 10/11; macOS 27+ on Apple Silicon (M series) only; Ubuntu 26.04+.
- Mobile: Android and iOS; HarmonyOS (鸿蒙) is planned for later. Do not generate a
  HarmonyOS platform shell, add its toolchain, or claim its support until the user
  confirms that step.
- Web is not supported. There is no `web/` target; do not add it back or treat Web
  compatibility as a requirement. Flutter's global device list may still show Chrome;
  that does not make it a target of this app.
- The version/architecture limits are support policy. Except for removing the Web
  target, step 1 did not change platform build settings; packaging steps must encode and
  verify them on the corresponding hosts. Windows 11, macOS, Ubuntu, Android, iOS, and
  HarmonyOS are not verified just because a Windows build passes.

Run the machine check after any production-code change:

```bash
dart run tool/check_architecture.dart
```

If it fails, fix the boundary. Do not weaken the checker to make a violation disappear.
If an approved dependency or layer legitimately requires a rule change, update the
checker, `docs/architecture.md`, and any affected normative docs together, and explain
why.

## Dependencies

- Add a runtime dependency only when the current confirmed step needs it. Prefer the
  standard library and existing packages.
- The foundation dependency is `agentic_harness`: hosted pub dependency with an exact
  version, no caret, no submodule. Step 3 checked the real API and pinned `2.2.0`; see
  [ADR 0001](docs/decisions/0001-agentic-harness-distribution.md). Any upgrade must
  re-check the real API and keep the vendor behind `src/harness/`.
- Only two model interfaces are in scope: OpenAI Responses (preferred OpenAI path) and
  Anthropic Messages. Local Strata is reached through its OpenAI Responses-compatible
  endpoint with an explicit base URL; it is not a third provider kind. Do not add
  another provider or local backend without the user confirming the scope change.
- Provider gateways in `packages/slh_adapters/lib/src/harness/providers/` may use
  `agentic_harness`'s built-in clients, but their public constructors/fields must use
  only SLH/Dart types (plus the optional generic `http.Client` test seam). Never add a
  raw HTTP/SSE implementation in UI/app, and only read API keys from environment or
  runtime input; never write them to docs, fixtures, logs, or source.
- Change dependency declarations in `pubspec.yaml`, then run `flutter pub get` from the
  repository root. Do not accept the default caret added by `flutter pub add` for
  `agentic_harness`; verify the lockfile resolves the exact declared version.
- No `dependency_overrides`, pub-cache edits, floating Git refs, or silent source
  changes. A real fork/patch requires user approval and an ADR update.
- New workspace members must be added to the root `pubspec.yaml` workspace list, use
  `resolution: workspace`, and be covered by the architecture checker and docs.

## Commands

Run repository tasks from the root unless noted:

```bash
flutter pub get
dart format apps/slh_app/lib apps/slh_app/bin apps/slh_app/test packages tool
dart format --output=none --set-exit-if-changed apps/slh_app/lib apps/slh_app/bin apps/slh_app/test packages tool
dart run tool/check_architecture.dart
flutter analyze

(cd packages/slh_domain && dart test)
(cd packages/slh_contracts && dart test)
(cd packages/slh_adapters && dart test)
(cd packages/slh_ui && flutter test)
(cd apps/slh_app && flutter test)
```

Important: run Flutter package tests from each package's own directory. Running the UI
tests from the workspace root can miss `material_ui` shader assets and produce a false
failure. Do not “fix” that by changing app code.

To launch the current shell on the host:

```bash
cd apps/slh_app
flutter run -d windows    # macOS: macos; Ubuntu 26.04+: linux; or a connected device
```

Build only what the current step requires. Report the exact platform, command, and
result. A Windows build says nothing about macOS 27+ (M series), Ubuntu 26.04+, iOS,
Android, or future HarmonyOS. Never label an unrun platform build as verified.

Minimal real-conversation CLI (step 4; explicit manual smoke only):

```bash
dart run apps/slh_app/bin/slh_chat.dart --help
# Key comes from the environment; never put a real key in a repository file.
SLH_API_KEY=... dart run apps/slh_app/bin/slh_chat.dart --provider openai --model <id>
```

## Workflow for a change

1. Read the current roadmap step and its acceptance criteria. Check working-tree status
   before editing; do not overwrite or revert unrelated user changes.
2. Outline the smallest change that satisfies the step. Identify which existing
   contracts and domain types it uses; do not create abstractions in anticipation.
3. Implement code in the owning layer. Follow naming and directory rules in
   `docs/conventions.md`. Keep shared state in Riverpod and vendor details in adapters.
4. Add or update tests for behavior, edge cases, cancellation/errors, and the relevant
   firewall. New UI states also need coverage in wide and compact layouts.
5. Update docs and roadmap when commands, dependencies, public contracts, policy,
   architecture, or current status change. Record decisions that are hard to reverse
   as ADRs under `docs/decisions/`.
6. Run all relevant checks from `docs/quality.md`. Review the diff and confirm it stays
   within the confirmed step.
7. Report what changed, what was actually run and passed, what remains unverified, and
   the next confirmation gate. Then stop.

Do not commit, push, rewrite history, or create releases unless the user explicitly asks.
Never discard uncommitted work. Night-session authorization (user, 2026-12-20):
automatic local `git commit` of verified milestones is allowed, but **push and
creating/moving/deleting tags remain forbidden unless the user explicitly instructs
them for that change**, even if they requested earlier pushes/tags.

## Prompt, context, and token changes

Any prompt/template/system-prompt change must answer R1: what specific behavior does each
new token buy? Record the expected behavior change, verification, and rollback.

- Stable system prefix must be byte-for-byte identical across turns; timestamps, IDs, and
  changing context stay in the dynamic section.
- Budget checks happen before every model request; compression triggers at configured
  thresholds, only when enabled.
- Compression/shortening must preserve file paths, parameters, error essentials, format
  constraints, and instructions (R6).
- Tool output trimming keeps head/tail, removes ANSI/noise/duplicates only, marks the
  truncation, and is configurable.
- Local/loopback Strata is single-session and single-agent with subagents forced off.
  Cloud connections may opt into the bounded foreground `delegate_task` subagent per
  ADR 0004; handoff, background subagents and unrestricted tools remain out of scope.
- Strategy switches and thresholds are configurable modules, never constants buried in
  widgets. When off, a strategy must make no behavioral change.
- Compression changes require the same-task before/after quality regression described in
  `docs/quality.md`. With no approved threshold or data, keep the strategy off and do
  not claim the quality is unchanged.
- Do not use `agentic_harness`'s characters/4 estimate as a precise number. SLH's own
  `TokenCount` and provenance-bearing `Usage` are authoritative for UI and decisions.

## UI rules that are easy to get wrong

- Read `docs/ui-design.md` before changing user-facing UI. The current design language is
  Prism / Lightfield · Iris (light) and Midnight Iris (dark). Both use the same semantic
  palette roles; the dark appearance is independently tuned (purple-ink canvas, raised
  violet surfaces, lifted iris budget instrument), never a naive color inversion.
- Theme and palette state are real, not decorative: `themeModeProvider` drives
  `MaterialApp.themeMode`; `SlhColors` is a `ThemeExtension` read with
  `SlhColors.of(context)`. Do not reintroduce static color references. The theme toggle
  is shown in the desktop conversation header and in all three compact pane headers.
  Theme choice is persisted in the local settings JSON (ADR 0006); do not revert it to in-memory-only.
- Preserve the three-pane information architecture: sessions, conversation, context/files.
  Current breakpoints: >= 1200 desktop shows all three panes; < 1200 falls back to one
  pane with a bottom NavigationBar. PC references are 16:9 / 16:10 and phone reference
  is 1:2. There is no tablet/mid-screen layout or screenshot requirement. All three
  destinations must remain reachable; changing width preserves the selected pane.
- Theme tokens live in `SlhColors` / `SlhTheme`. Reuse `SlhOverline`, `SlhBadge`,
  `SlhBrandMark`, and `SlhRadialGlow` instead of forking near-duplicate styles. Don't add
  image assets, font packages, UI kits, or animation libraries for a visual tweak.
- Entrance motion must be finite and respect `MediaQuery.disableAnimationsOf`; no
  continuous loops or high-frequency flashing. Decorative painters need a semantic-safe
  wrapper and shouldn't repaint needlessly. Theme-aware painters compare the palette
  in `shouldRepaint` so a light/dark switch never leaves stale colors behind.
- Streaming rendering is required once inference exists; do not wait for a full response.
- Provider [`ModelThinkingDelta`](packages/slh_domain/lib/src/model/model_event.dart)
  and `ModelToolCall*` events are shown as one-line collapsed disclosures that expand on
  click; never synthesize hidden chain-of-thought or tool activity. Code blocks use
  `code_highlighter.dart` over the full `highlight_fork` registry with theme-aware
  `SlhColors` tokens; do not replace it with the old regex colorizer or hardcode
  light-only/dark-only syntax colors.
- The token dashboard requires real prompt usage, savings, cache hits, and context
  composition when that feature is implemented. Unknown is “尚未估算”, never fake zero.
- The “后台任务” card in the context inspector is an honest empty/“待接入” state in step
  1. Do not add demo tasks, fake progress, or non-functional run/cancel buttons. Real
  task execution needs an explicitly confirmed step, a real task state source, and the
  semantics in `docs/ui-design.md` §9.1; background execution is now only a registered
  future pluggable candidate (`docs/tasks/pluggable-capabilities.md`) and must not
  silently enable `agentic_harness` background features or add fake switches.
- Strategy controls need real behavior; don't ship decorative switches. Tool actions need
  confirmation/undo capability before they are presented as executable.
- The dense conversation UI is real, not a mock: `ChatController` sends through the
  injected `ModelGateway`, renders provider-reported usage only when it exists, and
  shows subagent rows only from real `ModelSubagent*` events. Local Strata connections
  stay single-session; cloud connections may expose `delegate_task` per ADR 0004.
- Step 5 strategy controls must stay real: `ContextStrategyConfig` switches and
  `ToolOutputTruncationPolicy` thresholds are wired through the gateway/context
  manager factories; stable-prefix layering is an R3 invariant (default and fixed),
  not an off switch. Keep low-level `ContextStrategyConfig` default-off; app bootstrap
  defaults are on only because the user approved the 3% gate and normal-v6 evidence
  (summary via model fidelity prompt + deterministic local digest + answer reminder,
  truncation via R4). Never display hypothetical savings as measured savings.
- Keep the current `material_ui` import style (official Flutter Material package in this
  SDK). Don't reintroduce legacy imports without a concrete reason.
- Mobile is foreground interaction with manual triggers; no background service.

## Definition of done

- Only the confirmed step is in scope; non-goals are untouched.
- Code is formatted, architecture check passes, `flutter analyze` has no issues, and
  relevant tests pass. Real UI changes were inspected, not just analyzed.
- Same-change docs are complete and truthful; README is for humans, this file for agents,
  `docs/decisions/` explains durable choices.
- Known limitations and unverified platforms are stated explicitly.
- The final response points to the next confirmation gate and does not start it.
