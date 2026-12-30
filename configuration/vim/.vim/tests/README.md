# Completion regression tests

- Install Vim with jobs, channels, timers, and text properties.
- Install Python 3 for the fake completion command.
- Run from the repository root:

  ```sh
  vim -Nu NONE -n -es -S configuration/vim/.vim/tests/llm-complete.vim
  ```

The suite needs no model server. It checks output, bounded context input,
immediate job startup, identity-based ownership, cancellation, replacement,
late callbacks, timeout, startup failure, fast exits, file/timer cleanup
(including already-missing files), ghost-text removal, stale-context invalidation,
departure events, acceptance, and Tab fallback. It also drives the insert-mode
`<Plug>` mappings with `feedkeys()` and timers to check real mode transitions
and acceptance events, rather than only synthetic autocommands. Mode-exit checks
cover Escape, Ctrl-C, and Ctrl-O. Dismissal must cancel pending work immediately;
unloading an unrelated buffer must preserve the current request or suggestion.

Enablement and displayed suggestions remain buffer-local. Autocommands are
installed once and use one stale-context predicate. Text, cursor, and mode
changes check the captured context. Buffer and window departures dismiss the
current request or suggestion directly.

The completion command must finish writing stdout before it exits. The plugin
reads the output file on exit; background writers that outlive the command are
not supported.
