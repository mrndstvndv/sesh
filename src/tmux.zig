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

pub const Session = struct {
    id: []const u8,
    name: []const u8,
};

pub const NewSessionOpts = struct {
    name: ?[]const u8 = null,
    window_name: ?[]const u8 = null,
    detached: bool = true,
    command: ?[]const u8 = null,
};

pub const ListSessionsResult = struct {
    result: Result,
    sessions: ?[]Session,

    pub fn deinit(self: *ListSessionsResult, allocator: Allocator) void {
        if (self.sessions) |sessions| {
            allocator.free(sessions);
        }
        self.result.deinit();
    }
};

pub fn run(allocator: Allocator, args: []const []const u8) !Result {
    var argv_list = std.ArrayList([]const u8).init(allocator);
    defer argv_list.deinit();

    try argv_list.append("tmux");
    try argv_list.appendSlice(args);

    var child = std.process.Child.init(argv_list.items, allocator);
    child.stdout_behavior = .pipe;
    child.stderr_behavior = .pipe;

    try child.spawn();

    const stdout_reader = child.stdout.?.reader();
    const stderr_reader = child.stderr.?.reader();

    const stdout_data = try stdout_reader.readAllAlloc(allocator, std.math.maxInt(usize));
    errdefer allocator.free(stdout_data);

    const stderr_data = try stderr_reader.readAllAlloc(allocator, std.math.maxInt(usize));
    errdefer allocator.free(stderr_data);

    const term = try child.wait();

    return Result{
        .stdout = stdout_data,
        .stderr = stderr_data,
        .exit_code = @intCast(term.Exited),
        .allocator = allocator,
    };
}

pub fn hasServer(allocator: Allocator) !bool {
    const result = try run(allocator, &[_][]const u8{"list-sessions"});
    defer result.deinit();

    return result.success();
}

pub fn listSessions(allocator: Allocator) !ListSessionsResult {
    const result = try run(allocator, &[_][]const u8{ "list-sessions", "-F", "#{session_id}:#{session_name}" });

    if (!result.success()) {
        return ListSessionsResult{
            .result = result,
            .sessions = null,
        };
    }

    var lines = std.mem.splitScalar(u8, result.stdout, '\n');
    var sessions_list = std.ArrayList(Session).init(allocator);

    while (lines.next()) |line| {
        if (line.len == 0) continue;

        var parts = std.mem.splitScalar(u8, line, ':');
        const id = parts.first();
        const name = parts.rest();

        try sessions_list.append(Session{
            .id = id,
            .name = name,
        });
    }

    return ListSessionsResult{
        .result = result,
        .sessions = try sessions_list.toOwnedSlice(),
    };
}

pub fn newSession(allocator: Allocator, opts: NewSessionOpts) !Result {
    var args = std.ArrayList([]const u8).init(allocator);
    defer args.deinit();

    try args.append("new-session");

    if (opts.detached) {
        try args.append("-d");
    }

    if (opts.name) |name| {
        try args.append("-s");
        try args.append(name);
    }

    if (opts.window_name) |window_name| {
        try args.append("-n");
        try args.append(window_name);
    }

    if (opts.command) |cmd| {
        try args.append(cmd);
    }

    return run(allocator, args.items);
}

pub fn switchClient(allocator: Allocator, target: []const u8) !Result {
    return run(allocator, &[_][]const u8{ "switch-client", "-t", target });
}
