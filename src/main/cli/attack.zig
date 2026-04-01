const std = @import("std");
const da = @import("da");
const heys = @import("heys");
const cli = @import("../cli.zig");
const puts = cli.puts;
const print = cli.print;

pub fn parseAttackLastRound(argIter: *std.process.ArgIterator) !void {
    const b = try std.fmt.parseInt(u16, argIter.next().?, 16);
    const blockfile_0_path = argIter.next().?;
    const blockfile_1_path = argIter.next().?;

    var blockfile_0_file = try std.fs.cwd().openFile(blockfile_0_path, .{ .mode = .read_only });
    defer blockfile_0_file.close();

    var blockfile_1_file = try std.fs.cwd().openFile(blockfile_1_path, .{ .mode = .read_only });
    defer blockfile_1_file.close();

    const blockfile_0_file_reader = blockfile_0_file.reader(&.{});
    const blockfile_1_file_reader = blockfile_1_file.reader(&.{});

    var generator = da.AttackTripletFileGenerator.init(
        blockfile_0_file_reader,
        blockfile_1_file_reader,
    );

    try da.attackLastRound(0, b, &generator);
}
