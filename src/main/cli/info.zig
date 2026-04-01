const std = @import("std");
const cli = @import("../cli.zig");
const heys = @import("heys");
const da = @import("da");
const display = @import("display");

const print = cli.print;
const puts = cli.puts;

pub const InfoCommand = enum {
    sblock,
    @"sblock-dp-table",
};

pub fn parseInfoCli(argIterator: *std.process.ArgIterator) !void {
    const command = std.meta.stringToEnum(InfoCommand, argIterator.next() orelse {
        print("Must provide at leas one valid command from:\n", .{});
        cli.printPossibleCommands(InfoCommand);
        return error.HeysError;
    }) orelse {
        puts("Invalid command");
        return error.HeysError;
    };

    switch (command) {
        .sblock => display_sblock(),
        .@"sblock-dp-table" => display_sblock_dp2(),
    }
}

fn display_sblock() void {
    print("defined S-block:\nS = ( ", .{});
    for (0..heys.S.len) |s| {
        print("{X:01} ", .{heys.S[s]});
    }
    print(")\n", .{});

    for (0..16) |x| {
        const y = heys.sblock(@intCast(x));
        print("{X:01} -> {X:01} | {b:04} -> {b:04}\n", .{ x, y, x, y });
    }
}

fn display_sblock_dp2() void {
    const input_output_diff_counts = da.sblock_dp_table();

    // render header
    print("|{s:^6}", .{"a \\ b"});
    for (0..(1 << 4)) |o| {
        print("|{X:^6}", .{o});
    }
    print("|\n", .{});

    print("|{s:-^6}", .{"-"});
    for (0..(1 << 4)) |_| {
        print("|{s:-^6}", .{""});
    }
    print("|\n", .{});

    for (0..(1 << 4)) |i| {
        print("|{X:^6}", .{i});
        for (0..(1 << 4)) |o| {
            print("|{d:^6.3}", .{input_output_diff_counts[i][o]});
        }
        print("|\n", .{});
    }
}
