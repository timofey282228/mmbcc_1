const std = @import("std");
pub const print = std.debug.print;
pub const heys_cli = @import("cli/heys.zig");
pub const differential_search = @import("cli/differential_search.zig");
pub const info = @import("cli/info.zig");
pub const brute_differential_probability = @import("cli/brute_differential_probability.zig");
pub const generate_block_file = @import("cli/generate_block_file.zig");
pub const attack = @import("cli/attack.zig");
pub const Command = enum {
    heys,
    @"differential-search",
    info,
    @"brute-differential-probability",
    blockfile,
    @"attack-last-round",
};

pub fn puts(message: []const u8) void {
    print("{s}\n", .{message});
}

pub fn printPossibleCommands(comptime command_type: type) void {
    inline for (@typeInfo(command_type).@"enum".fields) |command| {
        std.debug.print(" - {s}\n", .{command.name});
    }
}
