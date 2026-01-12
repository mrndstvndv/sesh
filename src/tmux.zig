const std = @import("std");
const Allocator = std.mem.Allocator;
const cmd = @import("cmd.zig");

pub const Result = cmd.Result;

pub const Session = struct {
    id: []const u8,
    name: []const u8,
};

pub const Client = struct {
    pid: []const u8,
    tty: []const u8,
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

pub const ListClientsResult = struct {
    result: Result,
    clients: ?[]Client,

    pub fn deinit(self: *ListClientsResult, allocator: Allocator) void {
        if (self.clients) |clients| {
            allocator.free(clients);
        }
        self.result.deinit();
    }
};

pub fn run(allocator: Allocator, args: []const []const u8) !Result {
    var argv_list: std.ArrayListUnmanaged([]const u8) = .{};
    defer argv_list.deinit(allocator);

    try argv_list.append(allocator, "tmux");
    try argv_list.appendSlice(allocator, args);

    return cmd.run(allocator, argv_list.items);
}

pub fn hasServer(allocator: Allocator) !bool {
    var result = try run(allocator, &[_][]const u8{"list-sessions"});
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

    if (opts.command) |c| {
        try args.append(allocator, c);
    }

    return run(allocator, args.items);
}

pub fn switchClient(allocator: Allocator, target: []const u8) !Result {
    return run(allocator, &[_][]const u8{ "switch-client", "-t", target });
}

pub fn hasSession(allocator: Allocator, name: []const u8) !bool {
    var result = try run(allocator, &[_][]const u8{ "has-session", "-t", name });
    defer result.deinit();

    return result.success();
}

pub fn listClients(allocator: Allocator) !ListClientsResult {
    const result = try run(allocator, &[_][]const u8{ "list-clients", "-F", "#{client_pid}:#{client_tty}" });

    if (!result.success()) {
        return ListClientsResult{
            .result = result,
            .clients = null,
        };
    }

    var lines = std.mem.splitScalar(u8, result.stdout, '\n');
    var clients_list: std.ArrayListUnmanaged(Client) = .{};

    while (lines.next()) |line| {
        if (line.len == 0) continue;

        var parts = std.mem.splitScalar(u8, line, ':');
        const pid = parts.first();
        const tty = parts.rest();

        try clients_list.append(allocator, Client{
            .pid = pid,
            .tty = tty,
        });
    }

    return ListClientsResult{
        .result = result,
        .clients = try clients_list.toOwnedSlice(allocator),
    };
}

pub fn hasClient(allocator: Allocator) !bool {
    var result = try run(allocator, &[_][]const u8{"list-clients"});
    defer result.deinit();

    return result.success() and result.stdout.len > 0;
}
