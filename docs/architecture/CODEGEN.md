# Code generation

## The rule

Generated code lives only in `lib/generated/`, mirroring the path of the
source file. `lib/generated/`, `*.g.dart` and `*.freezed.dart` are in
`.gitignore`. Nothing generated is committed. `tool/verify.sh` fails if git
tracks a generated file.

A fresh clone does not compile until codegen has run. Run `bash tool/setup.sh`
after every clone and after every change to `pubspec.yaml`. It runs
`flutter pub get` and `dart run build_runner build`.

## What generates

- `riverpod_generator`: `@riverpod` providers.
- `freezed`: data classes (`CatalogInstallState`, `BrowseQuery`, ...).
- `drift_dev`: the database (`app_database.g.dart`).
- `json_serializable`: listed as a dev dependency; no source uses it today.

## Redirect

`build.yaml` sends `.g.dart` and `.freezed.dart` output to `lib/generated/`:

```yaml
source_gen|combining_builder:
  options:
    build_extensions:
      '^lib/{{}}.dart': 'lib/generated/{{}}.g.dart'
freezed|freezed:
  options:
    build_extensions:
      '^lib/{{}}.dart': 'lib/generated/{{}}.freezed.dart'
```

## Part directives

The part path is relative to the source file and points into
`lib/generated/`. Count the folders from `lib/`:

```dart
// lib/core/router/app_navigator.dart
part '../../generated/core/router/app_navigator.g.dart';

// lib/shared/titles/view_models/marks.dart
part '../../../generated/shared/titles/view_models/marks.g.dart';
```

If the path is wrong, `build_runner` prints the exact `part` line to use.
Read it. Do not guess.

## Day to day

```bash
dart run build_runner build   # once
dart run build_runner watch   # while developing
```

If you hit a stale-output conflict, delete `lib/generated/` and run
`bash tool/setup.sh`. Never leave a `build_runner watch` process running when
you finish.

When you rewrite a file that has a generated part, keep its `part` line.
Search for an existing type name before you add a new one.
