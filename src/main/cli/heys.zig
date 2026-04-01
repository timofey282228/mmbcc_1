const std = @import("std");
const heys = @import("heys");
const cli = @import("../cli.zig");
const puts = cli.puts;
const print = cli.print;

const CliHeysError = error{
    NoKeyFile,
    NoInputFile,
    NoOutputFile,
};

const HeysCommand = enum { encrypt, decrypt };

pub fn parseHeysCli(argIterator: *std.process.ArgIterator) !void {
    const command = std.meta.stringToEnum(HeysCommand, argIterator.next() orelse {
        print("Must provide at leas one valid command from:\n", .{});
        cli.printPossibleCommands(HeysCommand);
        return error.HeysError;
    }) orelse {
        puts("Invalid command");
        return error.HeysError;
    };

    switch (command) {
        HeysCommand.encrypt => try encrypt(argIterator),
        HeysCommand.decrypt => try parseDecrypt(argIterator),
    }
}

fn encrypt(argIterator: *std.process.ArgIterator) !void {
    const key_file_path = argIterator.next() orelse {
        return CliHeysError.NoKeyFile;
    };
    const input_file_path = argIterator.next() orelse {
        return CliHeysError.NoInputFile;
    };
    const output_file_path = argIterator.next() orelse {
        return CliHeysError.NoOutputFile;
    };
    print("key file: {s}\ninput file: {s}\noutput file: {s}\n", .{ key_file_path, input_file_path, output_file_path });
    var key = std.mem.zeroes([heys.Heys.EXPANDED_KEY_SIZE]u8);
    var key_file = std.fs.cwd().openFile(key_file_path, .{ .mode = .read_only }) catch |e| {
        print("Key file not found at {s}\n", .{key_file_path});
        return e;
    };
    var key_file_reader = key_file.reader(&key);
    try key_file_reader.interface.fill(key.len);
    print("Key: {X}\n", .{key});

    var input_file = std.fs.cwd().openFile(input_file_path, .{ .mode = .read_only }) catch |e| {
        print("Input file not found at {s}\n", .{input_file_path});
        return e;
    };

    var output_file = std.fs.cwd().createFile(output_file_path, .{}) catch |e| {
        print("Could not open {s} for writing\n", .{output_file_path});
        return e;
    };

    var input_buffer: [1024]u8 = undefined;
    var input_file_reader = input_file.reader(&input_buffer);

    var output_buffer: [1024]u8 = undefined;
    var output_file_writer = output_file.writer(&output_buffer);

    const heys_cipher = heys.Heys{ .round_keys = std.mem.bytesToValue(
        @FieldType(heys.Heys, "round_keys"),
        &key,
    ) };

    if (try input_file.getEndPos() % 2 != 0) {
        puts("Warning: input file is not 2-byte align and no padding has been implemented... THe last byte will be lost.");
    }

    while (true) {
        var data: [2]u8 = undefined;
        input_file_reader.interface.readSliceEndian(u8, &data, .little) catch |e| {
            if (e == error.EndOfStream) {
                break;
            } else {
                print("Error while reading from file {s}", .{input_file_path});
                return e;
            }
        };

        try heys_cipher.encrypt(&data);
        try output_file_writer.interface.writeAll(&data);
    }
    try output_file_writer.interface.flush();
}

pub const DecryptParamterParser = struct {
    key: ?[14]u8 = null,
    input_file_path: ?[]const u8 = null,
    output_file_path: ?[]const u8 = null,

    const DecryptParameters = struct {
        key: [14]u8,
        input_file_path: []const u8,
        output_file_path: []const u8,
    };

    fn keyFromFile(self: *@This(), path: []const u8) !void {
        if (self.key != null) {
            return error.CliKeyAlreadyProvided;
        }
        self.key = .{0} ** 14;
        var key_file = try std.fs.cwd().openFile(path, .{ .mode = .read_only });
        _ = try key_file.readAll(&self.key.?);
    }

    fn keyFromString(self: *@This(), key_string: []const u8) !void {
        if (self.key != null) {
            return error.CliKeyAlreadyProvided;
        }
        self.key = .{0} ** 14;
        if (14 > (try std.fmt.hexToBytes(&self.key.?, key_string)).len) {
            return error.CliKeyToShort;
        }
    }

    fn parse_next_positional(self: *@This(), positional: []const u8) !void {
        if (self.input_file_path == null) {
            self.input_file_path = positional;
            return;
        }
        if (self.output_file_path == null) {
            self.output_file_path = positional;
            return;
        }
        print("extra argument {s}", .{positional});
        return error.CliExtraArgument;
    }

    fn freeze(self: @This()) !DecryptParameters {
        return .{
            .key = self.key orelse {
                puts("Key must be provided via --key or --key-file");
                return error.CliMissingRequiredArgs;
            },
            .input_file_path = self.input_file_path orelse {
                puts("Input file argument required");
                return error.CliMissingRequiredArgs;
            },
            .output_file_path = self.output_file_path orelse {
                puts("Output file argument required");
                return error.CliMissingRequiredArgs;
            },
        };
    }

    pub fn parse(self: *@This(), argIterator: *std.process.ArgIterator) !DecryptParameters {
        while (argIterator.next()) |arg| {
            if (std.mem.eql(u8, "--key", arg)) {
                try self.keyFromString(argIterator.next() orelse {
                    puts("no key provided after --key");
                    return error.Cli;
                });
                continue;
            }
            if (std.mem.eql(u8, "--key-file", arg)) {
                try self.keyFromFile(argIterator.next() orelse {
                    puts("no keyfile path provided after --key-file");
                    return error.Cli;
                });
                continue;
            }
            try self.parse_next_positional(arg);
        }
        return try self.freeze();
    }
};

fn parseDecrypt(argIterator: *std.process.ArgIterator) !void {
    var decrypt_params_parser = DecryptParamterParser{};
    const parsed_decrypt_params = try decrypt_params_parser.parse(argIterator);
    try decrypt(parsed_decrypt_params.input_file_path, parsed_decrypt_params.output_file_path, parsed_decrypt_params.key);
}

fn decrypt(input_file_path: []const u8, output_file_path: []const u8, key: [heys.Heys.EXPANDED_KEY_SIZE]u8) !void {
    var input_file = std.fs.cwd().openFile(input_file_path, .{ .mode = .read_only }) catch |e| {
        print("Input file not found at {s}\n", .{input_file_path});
        return e;
    };

    var output_file = std.fs.cwd().createFile(output_file_path, .{}) catch |e| {
        print("Could not open {s} for writing\n", .{output_file_path});
        return e;
    };

    var input_buffer: [1024]u8 = undefined;
    var input_file_reader = input_file.reader(&input_buffer);

    var output_buffer: [1024]u8 = undefined;
    var output_file_writer = output_file.writer(&output_buffer);

    const heys_cipher = heys.Heys{ .round_keys = std.mem.bytesToValue(
        @FieldType(heys.Heys, "round_keys"),
        &key,
    ) };

    while (true) {
        var data: [2]u8 = undefined;
        input_file_reader.interface.readSliceEndian(u8, &data, .little) catch |e| {
            if (e == error.EndOfStream) {
                break;
            } else {
                print("Error while reading from file {s}", .{input_file_path});
                return e;
            }
        };

        try heys_cipher.decrypt(&data);
        try output_file_writer.interface.writeAll(&data);
    }
    try output_file_writer.interface.flush();
}
