# Riverpod

Riverpod 3 with code generation. Plain `Ref`, no per-provider `XyzRef` types.

## Two kinds of provider

- `providers/`: function providers for reads that need no methods.
- `view_models/`: `@riverpod` classes with state and actions.

```dart
// lib/modules/onboarding/providers/onboarding_picks_provider.dart
@riverpod
Future<List<TitleView>> onboardingPicks(Ref ref, String type) async {
  final repo = await ref.watch(titleRepositoryProvider.future);
  return repo.onboardingPicks(type);
}
```

## One-way dependencies

view -> view model -> repository -> database. A repository never reads a
provider. A view never touches the database. `titleRepositoryProvider`
(`lib/shared/titles/providers/title_repository_provider.dart`) is the one
place the repository gets its database.

## watch, read, listen

- `ref.watch` in `build`: rebuild when the value changes.
- `ref.read` in actions (button handlers, notifier methods).
- `ref.listen` for reactions that change state without rebuilding.
- `select` to rebuild on one field only.

## After an await

Check `ref.mounted` before you set state. The provider may have been rebuilt or
disposed while you waited.

```dart
// Browse.loadMore, lib/shared/titles/view_models/browse.dart
if (!ref.mounted) return;
state = AsyncData(_page(rows, state.value?.titles ?? current.titles));
```

Guard flags (`_loading`, `_filling`) are reset in `finally`, so a throw cannot
leave them stuck. In widgets, check `mounted` the same way.

## Marks: how features stay in step

`Marks` (`lib/shared/titles/view_models/marks.dart`) is the only writer of
single-title marks (watched, rating, review, favorite, watchlist, not interested) and the only broadcast
channel for them.

- Its state is the latest batch of changes, a fresh list each time. It is not
  the list of all marks.
- `Browse` and `Deck` call `ref.listen(marksProvider, ...)` and patch their own
  state in place. Marking a title does not reload the whole list, except when a filtered
  list gains a title it did not have.
- `titleById` uses `marksProvider.select(...)` so only the changed title is
  re-read:

```dart
ref.watch(marksProvider.select(
  (batch) => batch.where((m) => m.id == id && m.type == type).firstOrNull,
));
```

- Onboarding writes many marks at once. `Onboarding.complete` calls
  `repo.markAllWatched`, which writes all picks and the done flag in one
  transaction, then calls `Marks.publish(changed)` so open lists patch
  themselves.
- Features never call each other's notifiers. When two features must stay in
  step, put a provider in `shared/` that both read or listen to, as `Marks` does.

## Lifetime

Providers auto-dispose by default. `keepAlive: true` is only for state with
the lifetime of the app:

| Provider | Why it stays alive |
| --- | --- |
| `catalogInstaller`, `catalogInstall` | Install runs once; the gate and database both wait on it |
| `appDatabase` | One open database for the whole session |
| `titleRepository` | Holds the database and a genre-size cache |
| `marks` | Must outlive screens so every screen sees every change |
| `onboarding` | The "done" flag decides the first screen |
| `appRouter`, `appNavigator` | One router for the whole app |

`Browse` and `Deck` are auto-dispose and take a family argument (the query or
the title type). Each argument gets its own instance.

## Retry

Retry a failed provider with `ref.invalidate(provider)`. `AppGate` does this
for the install and onboarding errors. `appDatabase` watches
`catalogInstallProvider.select((s) => s.hasError)`, so a retry of the install
also rebuilds the database. See [ERROR-HANDLING](ERROR-HANDLING.md).

## Testing

`test/support/fakes.dart` has `testApp(...)`, which wraps the app in a
`ProviderScope` and replaces every provider the UI reads:

- `FakeMarks`, `FakeOnboarding`, `FakeBrowse`, `FakeDeck` subclass the real
  notifiers and override `build` and the actions.
- `deckProvider.overrideWith2((type) => FakeDeck(...))` overrides a family
  notifier.
- `titleByIdProvider.overrideWith((ref, arg) => ...)` overrides a function
  provider; `arg.$1` and `arg.$2` are the id and type.

Pass only what the test cares about; the rest has defaults. For database tests
use `openDb` from `test/support/test_catalog.dart` instead of fakes.
