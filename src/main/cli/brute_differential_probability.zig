const std = @import("std");
const da = @import("da");
const cli = @import("../cli.zig");
const puts = cli.puts;
const print = cli.print;

pub fn parseBruteDifferentialProbability(argIterator: *std.process.ArgIterator) !void {
    const parameters = try BruteDifferentialProbabilityParser.parse(argIterator);
    std.debug.print(
        "Bruting differential probability for (0x{x:04}, 0x{x:04}) over {d} rounds...\n",
        .{
            parameters.input_difference,
            parameters.output_difference,
            parameters.rounds,
        },
    );

    // generate random keys
    const keys = try std.heap.c_allocator.alloc(u16, parameters.rounds);
    defer std.heap.c_allocator.free(keys);
    var random = std.Random.Xoshiro256.init(@bitCast(std.time.microTimestamp()));
    random.fill(std.mem.sliceAsBytes(keys));

    puts("Generated keys:");
    for (keys) |key| {
        print("- {x:04}\n", .{key});
    }
    const bruted_prob = da.bruteRoundsDifferentialProbability(parameters.input_difference, parameters.output_difference, keys);
    print("Computed probability: {d}\n", .{bruted_prob});
}

pub const BruteDifferentialProbabilityParser = struct {
    input_difference: ?u16 = null,
    output_difference: ?u16 = null,
    rounds: usize = 5,

    const BruteDifferentialProbabilityParameters = struct {
        input_difference: u16,
        output_difference: u16,
        rounds: usize,
    };

    fn freeze(self: @This()) !BruteDifferentialProbabilityParameters {
        return .{
            .input_difference = self.input_difference orelse {
                puts("Input difference must be specified");
                return error.CliMissingRequiredArgs;
            },
            .output_difference = self.output_difference orelse {
                puts("Output difference must be specified");
                return error.CliMissingRequiredArgs;
            },
            .rounds = self.rounds,
        };
    }

    pub fn parse(argIterator: *std.process.ArgIterator) !BruteDifferentialProbabilityParameters {
        var self = @This(){};
        while (argIterator.next()) |arg| {
            if (std.mem.eql(u8, "--input-difference", arg)) {
                try self.parseInputDifference(argIterator.next() orelse {
                    puts("no input difference provided after --input-difference");
                    return error.Cli;
                });
                continue;
            }
            if (std.mem.eql(u8, "--output-difference", arg)) {
                try self.parseOutputDifference(argIterator.next() orelse {
                    puts("no output difference provided after --output-difference");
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
    pub fn parseOutputDifference(self: *@This(), arg: []const u8) !void {
        self.output_difference = try std.fmt.parseInt(u16, arg, 16);
    }
    pub fn parseRounds(self: *@This(), arg: []const u8) !void {
        self.rounds = try std.fmt.parseInt(usize, arg, 10);
    }
};
