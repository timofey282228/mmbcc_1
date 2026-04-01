const std = @import("std");

// V9
pub export const S = [_]u8{ 0xE, 0x9, 0x3, 0x7, 0xF, 0x4, 0xC, 0xB, 0x6, 0xA, 0xD, 0x1, 0x0, 0x5, 0x8, 0x2 };

// partially Grok AI 4.20 Expert suggested implementation :)
pub export const U = blk: {
    var inv: [S.len]u8 = undefined;
    for (S, 0..) |out, i| {
        inv[@intCast(out)] = @intCast(i);
    }
    break :blk inv;
};

pub extern fn permute(u16) u16;
pub extern fn sblock(u8) u8;

/// Inverse of `sblock`
pub extern fn ublock(u8) u8;

pub fn substitute(block: u16) u16 {
    var block_rs = block;
    const y1: u8 = sblock(@as(u8, @intCast(block_rs & 0xf)));
    block_rs >>= 4;
    const y2: u8 = sblock(@as(u8, @intCast(block_rs & 0xf)));
    block_rs >>= 4;
    const y3: u8 = sblock(@as(u8, @intCast(block_rs & 0xf)));
    block_rs >>= 4;
    const y4: u8 = sblock(@as(u8, @intCast(block_rs & 0xf)));
    const y: u16 = ((@as(u16, @intCast(y4)) << 12) | (@as(u16, @intCast(y3)) << 8) | (@as(u16, @intCast(y2)) << 4) | y1);
    return y;
}

/// Perform `ublock` on all 4-bit nibbles of a 16-bit block.
pub fn substitute_inverse(block: u16) u16 {
    var block_rs = block;
    const y1: u8 = ublock(@as(u8, @intCast(block_rs & 0xf)));
    block_rs >>= 4;
    const y2: u8 = ublock(@as(u8, @intCast(block_rs & 0xf)));
    block_rs >>= 4;
    const y3: u8 = ublock(@as(u8, @intCast(block_rs & 0xf)));
    block_rs >>= 4;
    const y4: u8 = ublock(@as(u8, @intCast(block_rs & 0xf)));
    const y: u16 = ((@as(u16, @intCast(y4)) << 12) | (@as(u16, @intCast(y3)) << 8) | (@as(u16, @intCast(y2)) << 4) | y1);
    return y;
}

pub const Heys = struct {
    const ROUNDS = 6;
    pub const EXPANDED_KEY_SIZE = @sizeOf(@FieldType(@This(), "round_keys"));
    round_keys: [ROUNDS + 1]u16,

    /// Encrypt given buffer in-place
    pub fn encrypt(self: @This(), data: []u8) !void {
        if (data.len % 2 != 0) {
            return error.DataNotPadded;
        }

        var blocks = std.mem.bytesAsSlice(u16, data);
        for (0..blocks.len) |block_i| {
            var block = blocks[block_i];
            for (0..ROUNDS) |round_i| {
                // Encryption round
                block = block ^ self.round_keys[round_i];
                block = substitute(block);
                block = permute(block);
            }
            // Final whitening
            blocks[block_i] = block ^ self.round_keys[self.round_keys.len - 1];
        }
    }

    /// Decrypt given buffer in-place
    pub fn decrypt(self: @This(), data: []u8) !void {
        if (data.len % 2 != 0) {
            return error.DataNotPadded;
        }

        var blocks = std.mem.bytesAsSlice(u16, data);
        for (0..blocks.len) |block_i| {
            var block = blocks[block_i];

            // Remove final whitening
            block = block ^ self.round_keys[self.round_keys.len - 1];
            for (0..ROUNDS) |round_i| {
                // Decryption round
                block = permute(block);
                block = substitute_inverse(block);
                block = block ^ self.round_keys[self.round_keys.len - 1 - 1 - round_i];
            }
            blocks[block_i] = block;
        }
    }
};

// MARK: sanity tests
test "byte ordering" {
    const byte_array = [_]u8{ 0x1d, 0x7a };
    const word: u16 = @bitCast(byte_array);
    try @import("std").testing.expectEqual(0x7A1D, word);
}

test "bit numbering" {
    const vector: u16 = 0b0111101000011101;
    try @import("std").testing.expectEqual(1, 1);

    const bit_0: bool = asm volatile (
        \\ xor %[ret], %[ret]
        \\ bt $0, %[vector]
        \\ adc $0, %[ret]
        : [ret] "={ax}" (-> bool),
        : [vector] "{bx}" (vector),
        : .{ .flags = true });
    const bit_4: bool = asm volatile (
        \\ xor %[ret], %[ret]
        \\ bt $4, %[vector]
        \\ adc $0, %[ret]
        : [ret] "={ax}" (-> bool),
        : [vector] "{bx}" (vector),
        : .{ .flags = true });
    const bit_5: bool = asm volatile (
        \\ xor %[ret], %[ret]
        \\ bt $5, %[vector]
        \\ adc $0, %[ret]
        : [ret] "={ax}" (-> bool),
        : [vector] "{bx}" (vector),
        : .{ .rflags = true });
    const bit_15: bool = asm volatile (
        \\ xor %[ret], %[ret]
        \\ bt $15, %[vector]
        \\ adc $0, %[ret]
        : [ret] "={ax}" (-> bool),
        : [vector] "{bx}" (vector),
        : .{ .flags = true });

    try @import("std").testing.expectEqual(true, bit_0);
    try @import("std").testing.expectEqual(true, bit_4);
    try @import("std").testing.expectEqual(false, bit_5);
    try @import("std").testing.expectEqual(false, bit_15);
}

// MARK: unit tests
test "heys permutation" {
    const in_block: u16 = 0b0111101000011101;
    const out_block: u16 = 0b0101100111001011;
    try @import("std").testing.expectEqual(out_block, permute(in_block));
}

test "permutation involution" {
    const block: u16 = 0xa7bd;
    try @import("std").testing.expectEqual(block, permute(permute(block)));
}

test "sblock and inverse sblock" {
    for (0..16) |x| {
        const x_u8: u8 = @intCast(x);
        try @import("std").testing.expectEqual(x_u8, ublock(sblock(x_u8)));
    }
}

test "substitute and inverse-substitute" {
    for (0..1 << 15) |x| {
        const x_sized: u16 = @intCast(x);
        try @import("std").testing.expectEqual(x_sized, substitute_inverse(substitute(x_sized)));
    }
}

// MARK: functional tests
test "expanded key size" {
    try std.testing.expectEqual((Heys.ROUNDS + 1) * 2, Heys.EXPANDED_KEY_SIZE);
}

test "encrypt-decrypt" {
    const input = [_]u8{
        0x0, 0x1, 0x2, 0x3, 0x4, 0x5, 0x6, 0x7,
        0x8, 0x9, 0xa, 0xb, 0xc, 0xd, 0xe, 0xf,
    };
    std.debug.print("Input: {any}\n", .{input});
    std.debug.print("Rounds: {d}\n", .{Heys.ROUNDS});

    var key: [(Heys.ROUNDS + 1) * 2]u8 = undefined;
    _ = std.os.linux.getrandom(&key, key.len, 0); // might be less that full buffer but for the test we don't care

    const h = Heys{
        .round_keys = std.mem.bytesToValue(
            @FieldType(Heys, "round_keys"),
            &key,
        ),
    };

    std.debug.print("Key: {any}\n", .{key});

    var data = @import("std").mem.bytesToValue(@TypeOf(input), &input);

    try h.encrypt(&data);
    std.debug.print("Encrypted: {any}\n", .{data});

    try h.decrypt(&data);
    std.debug.print("Decrypted: {any}\n", .{data});

    try @import("std").testing.expectEqual(input, data);
}

test "substitute x" {
    const x: u16 = 0x10;

    std.debug.print("Substitute x: {X:04} -> {X:04}\n", .{ x, substitute(x) });
}
