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

pub fn run(allocator: Allocator, argv: []const []const u8) !Result {
    var child = std.process.Child.init(argv, allocator);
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
