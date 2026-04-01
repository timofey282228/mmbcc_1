const std = @import("std");
const heys = @import("heys");

const SBlockDPTable = [16][16]f64;
const FixedInputDifferentialProbabilityList = std.AutoHashMap(u16, f64);

fn build_branch(
    input_difference: u16,
    p: f64,
    this_level_list: *FixedInputDifferentialProbabilityList,
    dp_cache: *FDPListCache,
) !void {
    var this_input_round_differentials = try dp_cache.get_for(input_difference);
    var this_input_round_differentials_iter = this_input_round_differentials.list.iterator();
    // for every possible round function differential with given `input_difference` ...
    while (this_input_round_differentials_iter.next()) |round_differential_entry| {
        const gamma = round_differential_entry.key_ptr.*;
        const q = round_differential_entry.value_ptr.*;

        // increase exiting branch probability
        // by incorporating the probability from this round differential's probability
        if (this_level_list.get(gamma)) |p_gamma| {
            const new_gamma_prob = p_gamma + p * q;
            try this_level_list.put(gamma, new_gamma_prob);
        }
        // add new branch with probability based on the current round function differential and current branch probability
        else {
            try this_level_list.put(gamma, p * q);
        }
    }
}

test "build_branch" {
    var cache = try FDPListCache.init(std.testing.allocator, sblock_dp_table());
    defer cache.deinit();
    var this_level_list = std.hash_map.AutoHashMap(u16, f64).init(std.testing.allocator);
    defer this_level_list.deinit();

    try build_branch(
        0x9999,
        1.0,
        &this_level_list,
        &cache,
    );

    const b = 0x0f00;
    const impossible_b = 0x4444;
    try std.testing.expectEqual(null, this_level_list.get(impossible_b));
    std.debug.print("Level: 0x{x:04}: {d}\n", .{ b, this_level_list.get(b).? });
}

fn check_boundaries(list: *FixedInputDifferentialProbabilityList, p_threshold: f64) !void {
    var removed_keys = std.AutoHashMap(u16, void).init(std.heap.c_allocator);
    try removed_keys.ensureTotalCapacity(list.count());
    var list_iterator = list.iterator();
    while (list_iterator.next()) |entry| {
        if (entry.value_ptr.* <= p_threshold) {
            try removed_keys.put(entry.key_ptr.*, void{});
        }
    }

    var remove_iterator = removed_keys.keyIterator();
    while (remove_iterator.next()) |remove_key| {
        _ = list.remove(remove_key.*);
    }
}

test "check_boundaries" {
    var list = FixedInputDifferentialProbabilityList.init(std.testing.allocator);
    defer list.deinit();
    try list.put(1, 1.0);
    try list.put(2, 0.5);
    try list.put(3, 0.25);
    try list.put(4, 0.000001);
    try check_boundaries(&list, 0.3);
    try std.testing.expect(list.contains(1));
    try std.testing.expect(list.contains(2));
    try std.testing.expect(!list.contains(3));
    try std.testing.expect(!list.contains(4));
}

pub fn DifferentialSearch(a: u16, p_threshold: f64, r: usize) !FixedInputDifferentialProbabilityList {
    const sblock_dp_precompute = sblock_dp_table();

    var prev_list = FixedInputDifferentialProbabilityList.init(std.heap.c_allocator);

    var list = FixedInputDifferentialProbabilityList.init(std.heap.c_allocator);

    var dp_cache = try FDPListCache.init(std.heap.c_allocator, sblock_dp_precompute);
    try list.put(a, 1.0);

    for (0..r) |_| {
        // make current list the previous list;
        // the "new" current list will be clear at the beginning of the next iteration
        std.mem.swap(FixedInputDifferentialProbabilityList, &prev_list, &list);
        list.clearRetainingCapacity();
        //  build branches
        var prev_list_iterator = prev_list.iterator();
        while (prev_list_iterator.next()) |entry| {
            try build_branch(
                entry.key_ptr.*,
                entry.value_ptr.*,
                &list,
                &dp_cache,
            );
        }

        // check boundaries
        try check_boundaries(&list, p_threshold);
    }
    prev_list.deinit();
    return list;
}

pub fn sblock_dp_table() SBlockDPTable {
    var probs_table = [_][16]f64{
        [_]f64{0.0} ** 16,
    } ** 16;

    for (0..std.math.maxInt(u4) + 1) |x| {
        for (0..std.math.maxInt(u4) + 1) |a| {
            const b = heys.sblock(@intCast(a ^ x)) ^ heys.sblock(@intCast(x));
            probs_table[a][b] += 1.0 / 16.0;
        }
    }

    return probs_table;
}

test "S-block differential probabilities table" {
    const probs_table = sblock_dp_table();
    std.debug.print("S-block differential probabilities\n", .{});
    @import("display").display_table_data(
        f64,
        16,
        16,
        probs_table,
        .{},
    );
}

pub fn u16u4parts(x: u16) [4]u4 {
    var parts: [4]u4 = undefined;
    var shifting_x = x;
    inline for (0..3) |p| {
        parts[p] = @as(u4, @truncate(shifting_x & 0xF));
        shifting_x >>= 4;
    }
    parts[3] = @as(u4, @truncate(shifting_x & 0xF));
    return parts;
}

test "u16u4parts" {
    const x = 0xabcd;
    try std.testing.expectEqual(
        [_]u4{ 0xd, 0xc, 0xb, 0xa },
        u16u4parts(x),
    );
}

fn substitution_dp(
    sblock_dps: [std.math.maxInt(u4) + 1][std.math.maxInt(u4) + 1]f64,
    a: u16,
    b: u16,
) f64 {
    const a_parts = u16u4parts(a);
    const b_parts = u16u4parts(b);
    var prob: f64 = 1.0;
    for (a_parts, b_parts) |ai, bi| {
        prob *= sblock_dps[ai][bi];
    }
    return prob;
}

test "substitution_dp(_, 0x4444, 0xFFFF)" {
    const a = 0x4444;
    const b = 0xFFFF;
    const sblock_dp = sblock_dp_table();
    const prob = substitution_dp(sblock_dp, a, b);
    std.debug.print("DP^S(0x{X:04}, 0x{X:04}) = {d}\n", .{ a, b, prob });
    try std.testing.expectApproxEqRel(0.00390625, prob, 1e-6);
}

fn substitution_dp_direct(a: u16, b: u16) f64 {
    var equals_count: usize = 0;
    for (0..std.math.maxInt(u16) + 1) |z| {
        const y = heys.substitute(@intCast(z));
        const yy = heys.substitute(@intCast(z ^ a));
        if (b == (y ^ yy)) {
            equals_count += 1;
        }
    }

    return @as(f64, @floatFromInt(equals_count)) / (std.math.maxInt(u16) + 1);
}

test "random substitution_dp_direct same as substitution_dp" {
    const iterations = 100;
    var random = std.Random.Xoroshiro128.init(@bitCast(std.time.microTimestamp()));
    const sblock_dp = sblock_dp_table();
    for (0..iterations) |_| {
        const a = random.random().int(u16);
        const b = random.random().int(u16);
        const direct_probability = substitution_dp_direct(@intCast(a), @intCast(b));
        const optimized_probability = substitution_dp(sblock_dp, @intCast(a), @intCast(b));
        try std.testing.expectEqual(
            direct_probability,
            optimized_probability,
        );
        std.debug.print("DP^S(0x{x:04}, 0x{x:04}) = {d}; ", .{ a, b, direct_probability });
    }
    std.debug.print("\n", .{});
}

test "Substitution DP is faster when using optimized path" {
    const iterations = 250;
    var random = std.Random.Xoroshiro128.init(@bitCast(std.time.microTimestamp()));
    const sblock_dp = sblock_dp_table();
    for (0..iterations) |_| {
        const a = random.random().int(u16);
        const b = random.random().int(u16);
        var timer = try std.time.Timer.start();
        const direct_probability = substitution_dp_direct(@intCast(a), @intCast(b));
        const direct_timed = timer.lap();
        const optimized_probability = substitution_dp(sblock_dp, @intCast(a), @intCast(b));
        const optimized_timed = timer.lap();
        try std.testing.expectEqual(
            direct_probability,
            optimized_probability,
        );
        try std.testing.expect(direct_timed > optimized_timed);
        std.debug.print("DP^S(0x{x:04}, 0x{x:04}) = {d}; ", .{ a, b, direct_probability });
        std.debug.print("Timing for direct: {d} For optimized: {d}\n", .{ direct_timed, optimized_timed });
    }
    std.debug.print("\n", .{});
}

// The "round function differential probabilities table" abstraction.
const FDPList = struct {
    list: std.hash_map.AutoHashMap(u16, f64),

    pub fn init(allocator: std.mem.Allocator, a: u16, sblock_dps: SBlockDPTable) !@This() {
        var self: @This() = .{ .list = std.hash_map.AutoHashMap(u16, f64).init(allocator) };
        try self.compute_for_a(a, sblock_dps);
        return self;
    }

    /// Precompute all DP^F(a, b) for given `a` and all `b`. Round function includes the permutation
    fn compute_for_a(self: *@This(), a: u16, sblock_dps: SBlockDPTable) !void {
        for (0..std.math.maxInt(u16) + 1) |b_usize| {
            const b: u16 = @intCast(b_usize);
            const dp_ab = substitution_dp(sblock_dps, a, b);
            if (dp_ab > 0.0) {
                // apply permutation to the output difference
                try self.list.put(heys.permute(b), dp_ab);
            }
        }
    }

    fn deinit(self: *@This()) void {
        self.list.deinit();
    }
};

test "FDPList" {
    const a = 0x4444;
    const b = 0xFFFF;
    const sblock_dps = sblock_dp_table();

    var list = try FDPList.init(std.testing.allocator, 0x4444, sblock_dps);
    defer list.deinit();

    const prob = list.list.get(0xFFFF);
    std.debug.print("FDPList({X:04}, {X:04}) = {d}\n", .{ a, b, prob.? });
}

const FDPListCache = struct {
    arena: std.heap.ArenaAllocator,
    map: std.hash_map.AutoHashMap(u16, FDPList),
    sblock_dps: SBlockDPTable,

    pub fn init(allocator: std.mem.Allocator, sblock_dps: SBlockDPTable) !@This() {
        return .{
            .arena = std.heap.ArenaAllocator.init(allocator),
            .map = std.hash_map.AutoHashMap(u16, FDPList).init(allocator),
            .sblock_dps = sblock_dps,
        };
    }

    pub fn deinit(self: *@This()) void {
        self.map.deinit();
        self.arena.deinit();
    }

    pub fn get_for(self: *@This(), input_difference: u16) !FDPList {
        if (!self.map.contains(input_difference)) {
            try self.map.put(
                input_difference,
                try FDPList.init(self.arena.allocator(), input_difference, self.sblock_dps),
            );
        }
        return self.map.get(input_difference).?;
    }
};

test "FDPListCache init deinit" {
    var listcache = try FDPListCache.init(std.testing.allocator, sblock_dp_table());
    defer listcache.deinit();
}

test "FDPListCache get for 0x4444 0xffff" {
    var listcache = try FDPListCache.init(std.testing.allocator, sblock_dp_table());
    defer listcache.deinit();
    const a = 0x4444;
    const b = 0xFFFF;

    const list_for_fiexed_a = try listcache.get_for(a);
    std.debug.print("FDPListCache get for 0x4444 0xffff: {d}\n", .{list_for_fiexed_a.list.get(b).?});
}

pub fn bruteRoundsDifferentialProbability(a: u16, b: u16, keys: []u16) f64 {
    var correct: usize = 0;
    for (0..std.math.maxInt(u16) + 1) |x| {
        var block: u16 = @intCast(x);
        var block_mod: u16 = @as(u16, @intCast(x)) ^ a;

        for (keys) |round_key| {
            block = round_key ^ block;
            block = heys.substitute(block);
            block = heys.permute(block);
            block_mod = round_key ^ block_mod;
            block_mod = heys.substitute(block_mod);
            block_mod = heys.permute(block_mod);
        }

        if (block ^ b == block_mod) {
            correct += 1;
        }
    }

    return @as(f64, @floatFromInt(correct)) / @as(f64, @floatFromInt(std.math.maxInt(u16) + 1));
}

pub fn writeAllPossibleBlocksFile(path: []const u8, appliedDifference: ?u16) !void {
    const file = try std.fs.cwd().createFile(path, .{ .truncate = true });
    for (0..std.math.maxInt(u16) + 1) |b| {
        var block: u16 = @intCast(b);
        if (appliedDifference) |difference| {
            block ^= difference;
        }
        try file.writeAll(std.mem.asBytes(&block));
    }
}

test "writeAllPossibleBlocksFile to devnull" {
    try writeAllPossibleBlocksFile("/dev/null", 0x1234);
}

pub const AttackTriplet = struct {
    c: u16,
    c_: u16,
};

pub const AttackTripletFileGenerator = struct {
    ciphertext_reader: std.fs.File.Reader,
    modified_ciphertext_reader: std.fs.File.Reader,

    pub fn init(ciphertext_reader: std.fs.File.Reader, modified_ciphertext_reader: std.fs.File.Reader) @This() {
        return .{
            .ciphertext_reader = ciphertext_reader,
            .modified_ciphertext_reader = modified_ciphertext_reader,
        };
    }

    pub fn next(self: *@This()) ?AttackTriplet {
        var c: u16 = undefined;
        var c_: u16 = undefined;

        self.ciphertext_reader.interface.readSliceAll(std.mem.asBytes(&c)) catch {
            return null;
        };
        self.modified_ciphertext_reader.interface.readSliceAll(std.mem.asBytes(&c_)) catch {
            return null;
        };

        return .{ .c = c, .c_ = c_ };
    }
};

pub fn decrypt_round(c: u16, k: u16) u16 {
    return heys.substitute_inverse(heys.permute(c)) ^ k;
}

pub fn attackLastRound(_: u16, b: u16, generator: *AttackTripletFileGenerator) !void {
    var key_correct_pairs: [std.math.maxInt(u16) + 1]u17 = std.mem.zeroes([std.math.maxInt(u16) + 1]u17);
    var old_max_key_index: usize = 0;
    while (generator.next()) |triplet| {
        // std.debug.print("{x:04}:{x:04}\n", .{ triplet.c, triplet.c_ });
        for (0..std.math.maxInt(u16) + 1) |key_usize| {
            const key: u16 = @intCast(key_usize);
            const y = heys.substitute_inverse(heys.permute(triplet.c ^ key));
            const y_ = heys.substitute_inverse(heys.permute(triplet.c_ ^ key));
            if (y ^ y_ == b) {
                key_correct_pairs[key] += 1;
            }
        }

        const current_max_key_index = std.mem.indexOfMax(u17, &key_correct_pairs);
        if (old_max_key_index != current_max_key_index) {
            old_max_key_index = current_max_key_index;
            std.debug.print("New likely key index: 0x{x:04} (seen {d} times)\n", .{ current_max_key_index, key_correct_pairs[current_max_key_index] });
        }
    }
    const max_key_index = std.mem.indexOfMax(u17, &key_correct_pairs);
    std.debug.print("Final max key index: {x:04} ({d} right pairs)\n", .{ max_key_index, key_correct_pairs[max_key_index] });
    std.debug.print("Recovered last round subkey bytes: {s}\n", .{std.fmt.hex(@as(u16, @intCast(max_key_index)))});
}
