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
    var argv_list: std.ArrayListUnmanaged([]const u8) = .{};
    defer argv_list.deinit(allocator);

    try argv_list.append(allocator, "tmux");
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
    var sessions_list: std.ArrayListUnmanaged(Session) = .{};

    while (lines.next()) |line| {
        if (line.len == 0) continue;

        var parts = std.mem.splitScalar(u8, line, ':');
        const id = parts.first();
        const name = parts.rest();

        try sessions_list.append(allocator, Session{
            .id = id,
            .name = name,
        });
    }

    return ListSessionsResult{
        .result = result,
        .sessions = try sessions_list.toOwnedSlice(allocator),
    };
}

pub fn newSession(allocator: Allocator, opts: NewSessionOpts) !Result {
    var args: std.ArrayListUnmanaged([]const u8) = .{};
    defer args.deinit(allocator);

    try args.append(allocator, "new-session");

    if (opts.detached) {
        try args.append(allocator, "-d");
    }

    if (opts.name) |name| {
        try args.append(allocator, "-s");
        try args.append(allocator, name);
    }

    if (opts.window_name) |window_name| {
        try args.append(allocator, "-n");
        try args.append(allocator, window_name);
    }

    if (opts.command) |cmd| {
        try args.append(allocator, cmd);
    }

    return run(allocator, args.items);
}

pub fn switchClient(allocator: Allocator, target: []const u8) !Result {
    return run(allocator, &[_][]const u8{ "switch-client", "-t", target });
}

pub fn hasSession(allocator: Allocator, name: []const u8) !bool {
    const result = try run(allocator, &[_][]const u8{ "has-session", "-t", name });
    defer result.deinit();

    return result.success();
}
