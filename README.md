# sesh

A tmux session manager for Termux. Quickly switch between or create predefined tmux sessions with a single command.

## Build & Run

```sh
zig build
zig build run -- [session_name]
```

Or after building, run directly:

```sh
./zig-out/bin/sesh [session_name]
```

Defaults to `main` session if no name is provided.
