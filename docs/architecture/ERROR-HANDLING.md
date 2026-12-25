# Error handling

There is no crash reporting and no global handler. Errors are handled where
they happen and shown in plain words.

## What the code does today

- Load state is `AsyncValue`. Screens branch on loading, error and data.
- A full-screen load error shows an error face with a retry that calls
  `ref.invalidate(provider)`. Examples: `AppGate` for the install and
  onboarding (`lib/app/app_gate.dart`), `DiscoverPage` for the deck,
  `LibraryPage` for the list.
- Paging failures keep the rows on screen. `Browse.loadMore` catches the
  error, leaves `state` as it is and lets the next scroll try again.
- Previous results stay visible while a new query loads, so a slow query does
  not blank the screen.
- A failed action (save a mark, save picks) shows a message (a snackbar on Android, an
  alert on iOS) through
  `showAppMessage` (`lib/core/design_system/components/app_message.dart`), for
  example "Could not save that. Try again."
- An interrupted catalog install is safe: see [CATALOG](CATALOG.md).
- Raw exceptions are never shown to the user. Copy is written by hand.

## Rules for new code

- Do not leave a `catch` empty. A silent catch needs a one-line comment that
  says why ignoring the error is correct:

  ```dart
  } catch (_) {
    // Keep what is shown; the next scroll retries.
  }
  ```

- When you catch and rethrow, use `rethrow`, or `Error.throwWithStackTrace`, so
  the stack trace survives. Never `throw e`.
- Every failure the user can cause by tapping needs a visible result: an error
  face, a snack, or the old content staying put.
- A paging or refresh failure never replaces loaded rows with an error face.
- Reset busy flags in `finally`. See [RIVERPOD](RIVERPOD.md).
- Check `ref.mounted` or `mounted` after an `await` before you set state or
  show a snack.
