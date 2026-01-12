const std = @import("std");
const sesh = @import("sesh");

pub fn main() !void {
    // Prints to stderr, ignoring potential errors.
    std.debug.print("All your {s} are belong to us.\n", .{"codebase"});
    try sesh.bufferedPrint();
}
