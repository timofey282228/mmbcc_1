const std = @import("std");
const print = @import("std").debug.print;

const TableOptions = struct {
    borders: union(enum) {
        off: void,
        on: []const u8,
    } = .{ .on = "|" },
    // FIXME: does not work as I expected it to
    comptime column_header_format: []const u8 = "{s:^6}",
    comptime row_header_format: []const u8 = "{s:^6}",
    comptime item_format: []const u8 = "{d:^6.3}",
};

pub fn display_table(
    comptime RH: type,
    comptime CH: type,
    comptime T: type,
    column_header: []const CH,
    row_header: []const RH,
    rows: []const []const T,
    options: TableOptions,
) void {
    const border = if (options.borders == .off) " " else options.borders.on;
    // render header
    for (column_header) |ch| {
        print("{s}" ++ options.column_header_format, .{ border, ch });
    }
    print("{s}\n", .{border});

    // mandatory markdown header separator
    for (0..column_header.len) |_| {
        print("|{s:-^6}", .{""});
    }
    print("|\n", .{});

    for (0.., rows) |r, row| {
        print("{s}" ++ options.row_header_format, .{ border, row_header[r] });
        for (row) |item| {
            print("{s}" ++ options.item_format, .{ border, item });
        }
        print("{s}\n", .{border});
    }
}

test "display table" {
    const column_headers = [_][]const u8{ " ", "a", "b", "c" };
    const row_headers = [_][]const u8{ "r1", "r2", "r3" };
    const rows = [_][]const u8{
        &[_]u8{ 1, 2, 3 },
        &[_]u8{ 4, 5, 6 },
        &[_]u8{ 7, 8, 9 },
    };

    display_table(
        []const u8,
        []const u8,
        u8,
        &column_headers,
        &row_headers,
        &rows,
        .{},
    );
}

pub fn display_table_data(
    comptime T: type,
    comptime n_rows: comptime_int,
    comptime n_cols: comptime_int,
    rows: [n_rows][n_cols]T,
    options: TableOptions,
) void {
    const border = if (options.borders == .off) " " else options.borders.on;

    for (rows) |row| {
        for (row) |item| {
            print("{s}" ++ options.item_format, .{ border, item });
        }
        print("{s}\n", .{border});
    }
}

test "display_table_data" {
    const rowlen = 2;
    const data = [_][rowlen]f64{
        [rowlen]f64{ 1.0, 1.0 },
        [rowlen]f64{ 1.0, 1.0 },
    };
    display_table_data(
        f64,
        2,
        rowlen,
        data,
        .{},
    );
}
