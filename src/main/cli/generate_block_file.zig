const std = @import("std");
const da = @import("da");
const cli = @import("../cli.zig");
const puts = cli.puts;
const print = cli.print;

pub fn parseGenerateBlockFile(argIterator: *std.process.ArgIterator) !void {
    const path = argIterator.next() orelse {
        puts("Provide a file path where to write blocks");
        return error.NoTargetPath;
    };

    const input_difference: ?u16 = blk: {
        const maybe_input_difference_str = argIterator.next();
        if (maybe_input_difference_str) |input_difference_str| {
            break :blk try std.fmt.parseInt(u16, input_difference_str, 16);
        }
        break :blk null;
    };

    try da.writeAllPossibleBlocksFile(path, input_difference);
}
