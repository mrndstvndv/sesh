const std = @import("std");
const sesh = @import("sesh");
const tmux = sesh.tmux;
const termux = sesh.termux;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    var result = try sesh.tmux.listSessions(allocator);
    defer result.deinit(allocator);

    var stdout_writer: sesh.StdoutWriter = .{};
    const stdout = stdout_writer.init();
    defer stdout.flush() catch {};

    if (result.sessions) |sessions| {
        for (sessions) |session| {
            try stdout.print("{s}: {s}\n", .{ session.id, session.name });
        }
    } else {
        var main_result = try tmux.newSession(allocator, .{
            .name = "main",
            .detached = true,
        });
        defer main_result.deinit();

        var run_res = try termux.runShellBackground(allocator, "echo hi > ~/test.txt");
        defer run_res.deinit();

        try stdout.print("No tmux sessions found (stderr: {s})\n", .{result.result.stderr});
    }
}
