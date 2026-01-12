const std = @import("std");
const sesh = @import("sesh");
const tmux = sesh.tmux;
const termux = sesh.termux;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    var args = std.process.args();
    _ = args.skip();
    const session = args.next() orelse "main";

    var result = try sesh.tmux.listSessions(allocator);
    defer result.deinit(allocator);

    var stdout_writer: sesh.StdoutWriter = .{};
    const stdout = stdout_writer.init();
    defer stdout.flush() catch {};

    const had_server = try tmux.hasServer(allocator);

    if (std.mem.eql(u8, session, "main")) {
        if (!try tmux.hasSession(allocator, session)) {
            var new_result = try tmux.newSession(allocator, .{
                .name = session,
                .detached = true,
            });
            defer new_result.deinit();
        }
    }

    if (std.mem.eql(u8, session, "alpine")) {
        if (!try tmux.hasSession(allocator, session)) {
            var new_result = try tmux.newSession(allocator, .{
                .name = session,
                .detached = true,
                .command = "sudo ./start.sh steven",
            });
            defer new_result.deinit();
        }
    }

    if (std.mem.eql(u8, session, "proputer")) {
        if (!try tmux.hasSession(allocator, session)) {
            var new_result = try tmux.newSession(allocator, .{
                .name = session,
                .detached = true,
                .command = "ssh steven@proputer.local",
            });
            defer new_result.deinit();
        }
    }

    var switch_res = try tmux.switchClient(allocator, session);
    defer switch_res.deinit();

    if (!had_server or !try tmux.hasClient(allocator)) {
        var attach_res = try termux.runShellForeground(allocator, "tmux attach");
        defer attach_res.deinit();
    } else {
        var terminal_result = try termux.openTerminal(allocator);
        defer terminal_result.deinit();
    }
}
