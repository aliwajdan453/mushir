# Agent guardrails

General traps. The workflow is in [RULES.md](../../RULES.md); the hard rules
are in [AGENTS.md](../../AGENTS.md).

## Scope the reading to the ask

- Named files are the working set. Open them, make the change, analyze them.
  Do not open siblings "for context" first.
- A one-file change reads the target and the one component it calls. Reading
  five or more files for a scoped edit is a miss.
- Broad exploration is for a new feature or when the maintainer says
  "investigate".

## Reuse before building

- Check `lib/core/design_system/components/`, `lib/shared/` and the framework
  first. Prefer the native widget.
- Logic duplicated across two views moves to one helper.
- Grep for a type name before you add one.
- Colours come from tokens. No token fits? Ask.

## Codegen

- Keep the `part` line when you rewrite a file with generated code. Paths are
  in [CODEGEN](CODEGEN.md).
- Never commit anything under `lib/generated/`.
- After you change `@riverpod` or freezed code, run `bash tool/setup.sh`
  before you analyze. Stale output causes false errors.

## Navigation

- A pushed page's Future completes when it pops. Do not `await` `openTitle`
  and then reset state, or you act after the user comes back.
- Use `go`-style replacement for gate to destination moves, not `push`, or
  popping loops back through the gate.
- Use `context.dismissOverlay()` for sheets and dialogs. Do not nest
  scaffolds.
- If you add a gate screen, search every call site that opens the guarded
  route.

## Running and verifying the app

- Do not pipe `flutter run` or chain `sleep`. Run it in the background with
  output to a log file, or drive it through the Dart MCP.
- Silence from `flutter run` is not a hang. Check `ps` and
  `xcrun simctl list devices | grep Booted` before you kill it.
- After the last edit, hot reload or hot restart before you claim a fix works.
  Hot restart after you change providers, routes or assets.
- Stop every process you start (`flutter run`, `build_runner watch`, the
  frontend server). Never kill one you did not start without asking.
- If `flutter test` hangs (exit 137), retry once, then report it.
- Use an existing simulator. Never create or clone one.
- Quote globs in zsh.

## UI inspection through the Dart MCP

1. `dtd(command: "listDtdUris")`, then `dtd(command: "connect", uri: ...)`,
   then `dtd(command: "listConnectedApps")`.
2. `hot_reload` for widget changes, `hot_restart` for providers, routes or
   assets. Then `get_runtime_errors` with `clearRuntimeErrors: true`.
3. `widget_inspector` with `get_widget_tree` and `summaryOnly: true` checks
   what is really on screen.
4. Take one screenshot per check. Compare spacing, text, colour and safe areas
   with the design.
5. `flutter_driver_command` (tap, scroll, text) needs an entry point that calls
   `enableFlutterDriverExtension()`. This repo has none, and `lib/main.dart`
   must not get one. Without it, inspect and screenshot only.
6. For gestures, swipes and timing, write `not verified on device` unless you
   ran them on a device or simulator.

## Sub-agent briefs

- Give each brief: scope, files, rules, a word cap, and "hand back partial
  findings before the turn limit". Set the model explicitly.
- Never trust a cheaper model's claim. Spot-check it and read its diff.
- Do not let two builders edit the same files.

## Decisions that belong to the maintainer

Ask, in one short question, instead of choosing:

- Which of two conflicting docs or code paths is correct.
- Adding or changing a dependency, or a vendor.
- A database schema or migration change.
- Anything about TMDB data or terms, and anything that publishes or removes
  data from the repo.
- A feature whose platform behaviour you have not checked.
- Any git write.
