const std = @import("std");
const heys = @import("heys");
const difa = @import("differential_analysis");
const cli = @import("main/cli.zig");
const parseHeysCli = cli.heys_cli.parseHeysCli;
const Command = cli.Command;

const print = std.debug.print;
fn puts(message: []const u8) void {
    print("{s}\n", .{message});
}

pub fn main() !u8 {
    var argIterator = std.process.args();
    _ = argIterator.skip(); // program name
    const command = std.meta.stringToEnum(Command, argIterator.next() orelse {
        print("Must provide at leas one valid command from\n", .{});
        cli.printPossibleCommands(Command);
        return 1;
    }) orelse {
        puts("Invalid command");
        return 1;
    };

    switch (command) {
        .heys => try parseHeysCli(&argIterator),
        .@"differential-search" => try cli.differential_search.parseDifferentialSearch(&argIterator),
        .info => try cli.info.parseInfoCli(&argIterator),
        .@"brute-differential-probability" => try cli.brute_differential_probability.parseBruteDifferentialProbability(&argIterator),
        .blockfile => try cli.generate_block_file.parseGenerateBlockFile(&argIterator),
        .@"attack-last-round" => try cli.attack.parseAttackLastRound(&argIterator),
    }

    return 0;
}
