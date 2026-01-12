//! By convention, root.zig is the root source file when making a library.

const std = @import("std");

pub const tmux = @import("tmux.zig");
pub const termux = @import("termux.zig");

pub const StdoutWriter = struct {
    buf: [4096]u8 = undefined,
    writer: std.fs.File.Writer = undefined,

    pub fn init(self: *StdoutWriter) *std.io.Writer {
        self.writer = std.fs.File.stdout().writer(&self.buf);
        return &self.writer.interface;
    }
};
