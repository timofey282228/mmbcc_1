const std = @import("std");
const da = @import("da");
const cli = @import("../cli.zig");
const puts = cli.puts;
const print = cli.print;

pub fn parseDifferentialSearch(argIterator: *std.process.ArgIterator) !void {
    const dpp = try DifferentialSearchParameterParser.parse(argIterator);
    var differentials = try da.DifferentialSearch(
        dpp.input_difference,
        dpp.p_threshold,
        dpp.rounds,
    );
    defer differentials.deinit();
    var differentials_iter = differentials.iterator();
    while (differentials_iter.next()) |differential_entry| {
        std.debug.print(
            "{x:04} : {d}\n",
            .{ differential_entry.key_ptr.*, differential_entry.value_ptr.* },
        );
    }
}

pub const DifferentialSearchParameterParser = struct {
    input_difference: ?u16 = null,
    p_threshold: ?f64 = null,
    rounds: usize = 5,

    const DifferentialSearchParameters = struct {
        input_difference: u16,
        p_threshold: f64,
        rounds: usize,
    };

    fn freeze(self: @This()) !DifferentialSearchParameters {
        return .{
            .input_difference = self.input_difference orelse {
                puts("Input difference must be specified");
                return error.CliMissingRequiredArgs;
            },
            .p_threshold = self.p_threshold orelse {
                puts("Differential probability threshold must be specified");
                return error.CliMissingRequiredArgs;
            },
            .rounds = self.rounds,
        };
    }

    pub fn parse(argIterator: *std.process.ArgIterator) !DifferentialSearchParameters {
        var self = @This(){};
        while (argIterator.next()) |arg| {
            if (std.mem.eql(u8, "--input-difference", arg)) {
                try self.parseInputDifference(argIterator.next() orelse {
                    puts("no input difference provided after --input-difference");
                    return error.Cli;
                });
                continue;
            }
            if (std.mem.eql(u8, "--p-threshold", arg)) {
                try self.parsePThreshold(argIterator.next() orelse {
                    puts("no probability threshold provided after --p-threshold");
                    return error.Cli;
                });
                continue;
            }
            if (std.mem.eql(u8, "--rounds", arg)) {
                try self.parseRounds(argIterator.next() orelse {
                    puts("no rounds provided after --rounds");
                    return error.Cli;
                });
                continue;
            }
        }
        return try self.freeze();
    }

    pub fn parseInputDifference(self: *@This(), arg: []const u8) !void {
        self.input_difference = try std.fmt.parseInt(u16, arg, 16);
    }
    pub fn parsePThreshold(self: *@This(), arg: []const u8) !void {
        self.p_threshold = try std.fmt.parseFloat(f64, arg);
    }
    pub fn parseRounds(self: *@This(), arg: []const u8) !void {
        self.rounds = try std.fmt.parseInt(usize, arg, 10);
    }
};
