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

    if (!try tmux.hasServer(allocator)) {
        if (!try tmux.hasSession(allocator, "main")) {
            var new_result = try tmux.newSession(allocator, .{
                .name = "main",
                .detached = true,
            });
            defer new_result.deinit();
        }
    }

    _ = try termux.openTerminal(allocator);
}
