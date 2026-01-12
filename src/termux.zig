const std = @import("std");
const Allocator = std.mem.Allocator;

pub const Result = struct {
    stdout: []const u8,
    stderr: []const u8,
    exit_code: u8,
    allocator: Allocator,

    pub fn success(self: Result) bool {
        return self.exit_code == 0;
    }

    pub fn deinit(self: *Result) void {
        self.allocator.free(self.stdout);
        self.allocator.free(self.stderr);
    }
};

pub const SessionAction = enum(u8) {
    switch_to_new_and_open = 0,
    keep_current_and_open = 1,
    keep_current_no_open = 2,
    switch_to_new_no_open = 3,

    pub fn toString(self: SessionAction) []const u8 {
        return switch (self) {
            .switch_to_new_and_open => "0",
            .keep_current_and_open => "1",
            .keep_current_no_open => "2",
            .switch_to_new_no_open => "3",
        };
    }
};

pub const RunCommandOpts = struct {
    /// Absolute path to the executable (mandatory)
    command_path: []const u8,
    /// Arguments to pass to the executable
    arguments: ?[]const []const u8 = null,
    /// Current working directory (defaults to $HOME)
    workdir: ?[]const u8 = null,
    /// Run in background (true) or foreground terminal session (false)
    background: bool = false,
    /// Session action for foreground commands
    session_action: SessionAction = .switch_to_new_and_open,
    /// stdin data to pass to the command
    stdin: ?[]const u8 = null,
    /// Label for the command (for logging)
    command_label: ?[]const u8 = null,
    /// Description of the command (markdown, for logging)
    command_description: ?[]const u8 = null,
};

/// Runs `am` command with the given arguments
pub fn runAm(allocator: Allocator, args: []const []const u8) !Result {
    var argv_list: std.ArrayListUnmanaged([]const u8) = .{};
    defer argv_list.deinit(allocator);

    try argv_list.append(allocator, "am");
    try argv_list.appendSlice(allocator, args);

    var child = std.process.Child.init(argv_list.items, allocator);
    child.stdout_behavior = .Pipe;
    child.stderr_behavior = .Pipe;

    try child.spawn();

    const stdout_data = try child.stdout.?.readToEndAlloc(allocator, std.math.maxInt(usize));
    errdefer allocator.free(stdout_data);

    const stderr_data = try child.stderr.?.readToEndAlloc(allocator, std.math.maxInt(usize));
    errdefer allocator.free(stderr_data);

    const term = try child.wait();

    return Result{
        .stdout = stdout_data,
        .stderr = stderr_data,
        .exit_code = @intCast(term.Exited),
        .allocator = allocator,
    };
}

/// Sends a RUN_COMMAND intent to Termux via `am startservice`.
/// Note: Getting command results back is not possible with `am startservice`,
/// this only starts the command. Use Java/pending intents for result capture.
pub fn runCommand(allocator: Allocator, opts: RunCommandOpts) !Result {
    var args: std.ArrayListUnmanaged([]const u8) = .{};
    defer args.deinit(allocator);

    // Track allocated strings that need cleanup
    var joined_args: ?[]const u8 = null;
    defer if (joined_args) |ja| allocator.free(ja);

    // Base command
    try args.appendSlice(allocator, &.{
        "startservice",
        "--user",
        "0",
        "-n",
        "com.termux/com.termux.app.RunCommandService",
        "-a",
        "com.termux.RUN_COMMAND",
    });

    // Command path (mandatory)
    try args.appendSlice(allocator, &.{
        "--es",
        "com.termux.RUN_COMMAND_PATH",
        opts.command_path,
    });

    // Arguments (comma-separated for --esa)
    if (opts.arguments) |arguments| {
        if (arguments.len > 0) {
            joined_args = try std.mem.join(allocator, ",", arguments);

            try args.appendSlice(allocator, &.{
                "--esa",
                "com.termux.RUN_COMMAND_ARGUMENTS",
                joined_args.?,
            });
        }
    }

    // Working directory
    if (opts.workdir) |workdir| {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_WORKDIR",
            workdir,
        });
    }

    // Background mode
    try args.appendSlice(allocator, &.{
        "--ez",
        "com.termux.RUN_COMMAND_BACKGROUND",
        if (opts.background) "true" else "false",
    });

    // Session action (for foreground commands)
    if (!opts.background) {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_SESSION_ACTION",
            opts.session_action.toString(),
        });
    }

    // stdin
    if (opts.stdin) |stdin| {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_STDIN",
            stdin,
        });
    }

    // Command label
    if (opts.command_label) |label| {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_COMMAND_LABEL",
            label,
        });
    }

    // Command description
    if (opts.command_description) |desc| {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_COMMAND_DESCRIPTION",
            desc,
        });
    }

    return runAm(allocator, args.items);
}

/// Convenience function to run a shell command in the background
pub fn runShellBackground(allocator: Allocator, shell_command: []const u8) !Result {
    return runCommand(allocator, .{
        .command_path = "/data/data/com.termux/files/usr/bin/sh",
        .arguments = &.{ "-c", shell_command },
        .background = true,
    });
}

/// Convenience function to run a shell command in a foreground terminal session
pub fn runShellForeground(allocator: Allocator, shell_command: []const u8) !Result {
    return runCommand(allocator, .{
        .command_path = "/data/data/com.termux/files/usr/bin/sh",
        .arguments = &.{ "-c", shell_command },
        .background = false,
    });
}

/// Convenience function to run a script via stdin in background
pub fn runScriptBackground(allocator: Allocator, script: []const u8, interpreter: []const u8) !Result {
    return runCommand(allocator, .{
        .command_path = interpreter,
        .stdin = script,
        .background = true,
    });
}

/// Convenience function to open a new Termux terminal session
pub fn openTerminal(allocator: Allocator) !Result {
    return runAm(allocator, &.{
        "start",
        "--user",
        "0",
        "-n",
        "com.termux/com.termux.HomeActivity",
    });
}
