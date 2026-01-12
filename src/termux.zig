const std = @import("std");
const Allocator = std.mem.Allocator;
const cmd = @import("cmd.zig");

pub const Result = cmd.Result;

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
    command_path: []const u8,
    arguments: ?[]const []const u8 = null,
    workdir: ?[]const u8 = null,
    background: bool = false,
    session_action: SessionAction = .switch_to_new_and_open,
    stdin: ?[]const u8 = null,
    command_label: ?[]const u8 = null,
    command_description: ?[]const u8 = null,
};

pub fn runAm(allocator: Allocator, args: []const []const u8) !Result {
    var argv_list: std.ArrayListUnmanaged([]const u8) = .{};
    defer argv_list.deinit(allocator);

    try argv_list.append(allocator, "am");
    try argv_list.appendSlice(allocator, args);

    return cmd.run(allocator, argv_list.items);
}

pub fn runCommand(allocator: Allocator, opts: RunCommandOpts) !Result {
    var args: std.ArrayListUnmanaged([]const u8) = .{};
    defer args.deinit(allocator);

    var joined_args: ?[]const u8 = null;
    defer if (joined_args) |ja| allocator.free(ja);

    try args.appendSlice(allocator, &.{
        "startservice",
        "--user",
        "0",
        "-n",
        "com.termux/com.termux.app.RunCommandService",
        "-a",
        "com.termux.RUN_COMMAND",
    });

    try args.appendSlice(allocator, &.{
        "--es",
        "com.termux.RUN_COMMAND_PATH",
        opts.command_path,
    });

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

    if (opts.workdir) |workdir| {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_WORKDIR",
            workdir,
        });
    }

    try args.appendSlice(allocator, &.{
        "--ez",
        "com.termux.RUN_COMMAND_BACKGROUND",
        if (opts.background) "true" else "false",
    });

    if (!opts.background) {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_SESSION_ACTION",
            opts.session_action.toString(),
        });
    }

    if (opts.stdin) |stdin| {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_STDIN",
            stdin,
        });
    }

    if (opts.command_label) |label| {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_COMMAND_LABEL",
            label,
        });
    }

    if (opts.command_description) |desc| {
        try args.appendSlice(allocator, &.{
            "--es",
            "com.termux.RUN_COMMAND_COMMAND_DESCRIPTION",
            desc,
        });
    }

    return runAm(allocator, args.items);
}

pub fn runShellBackground(allocator: Allocator, shell_command: []const u8) !Result {
    return runCommand(allocator, .{
        .command_path = "/data/data/com.termux/files/usr/bin/sh",
        .arguments = &.{ "-c", shell_command },
        .background = true,
    });
}

pub fn runShellForeground(allocator: Allocator, shell_command: []const u8) !Result {
    return runCommand(allocator, .{
        .command_path = "/data/data/com.termux/files/usr/bin/sh",
        .arguments = &.{ "-c", shell_command },
        .background = false,
    });
}

pub fn runScriptBackground(allocator: Allocator, script: []const u8, interpreter: []const u8) !Result {
    return runCommand(allocator, .{
        .command_path = interpreter,
        .stdin = script,
        .background = true,
    });
}

pub fn openTerminal(allocator: Allocator) !Result {
    return runAm(allocator, &.{
        "start",
        "--user",
        "0",
        "-n",
        "com.termux/com.termux.HomeActivity",
    });
}
