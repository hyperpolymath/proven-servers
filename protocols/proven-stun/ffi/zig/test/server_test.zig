// SPDX-License-Identifier: MPL-2.0
// Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
//
// The STUN Binding server: the published vectors of RFC 5769, malformed input, and a real UDP
// exchange on the loopback interface.

const std = @import("std");
const stun = @import("stun");
const server_mod = @import("server");
const wire = server_mod.wire;
const testing = std.testing;
const posix = std.posix;

const transaction = [_]u8{ 0xb7, 0xe7, 0xa7, 0x01, 0xbc, 0x34, 0xd6, 0x86, 0xfa, 0x87, 0xdf, 0xae };
const cookie = [_]u8{ 0x21, 0x12, 0xa4, 0x42 };

// RFC 5769 section 2.1: a request with SOFTWARE, PRIORITY, ICE-CONTROLLED, USERNAME,
// MESSAGE-INTEGRITY and FINGERPRINT.
const rfc5769_request = [_]u8{ 0x00, 0x01, 0x00, 0x58 } ++ cookie ++ transaction ++
    [_]u8{ 0x80, 0x22, 0x00, 0x10 } ++ "STUN test client".* ++
    [_]u8{ 0x00, 0x24, 0x00, 0x04, 0x6e, 0x00, 0x01, 0xff } ++
    [_]u8{ 0x80, 0x29, 0x00, 0x08, 0x93, 0x2f, 0xf9, 0xb1, 0x51, 0x26, 0x3b, 0x36 } ++
    [_]u8{ 0x00, 0x06, 0x00, 0x09 } ++ "evtj:h6vY   ".* ++
    [_]u8{ 0x00, 0x08, 0x00, 0x14, 0x9a, 0xea, 0xa7, 0x0c, 0xbf, 0xd8, 0xcb, 0x56 } ++
    [_]u8{ 0x78, 0x1e, 0xf2, 0xb5, 0xb2, 0xd3, 0xf2, 0x49, 0xc1, 0xb5, 0x71, 0xa2 } ++
    [_]u8{ 0x80, 0x28, 0x00, 0x04, 0xe5, 0x7a, 0x3b, 0xcf };

// RFC 5769 sections 2.2 and 2.3: the XOR-MAPPED-ADDRESS attributes for this transaction.
const rfc5769_xor_ip4 = [_]u8{ 0x00, 0x20, 0x00, 0x08, 0x00, 0x01, 0xa1, 0x47, 0xe1, 0x12, 0xa6, 0x43 };
const rfc5769_xor_ip6 = [_]u8{ 0x00, 0x20, 0x00, 0x14, 0x00, 0x02, 0xa1, 0x47, 0x01, 0x13, 0xa9, 0xfa } ++
    [_]u8{ 0xa5, 0xd3, 0xf1, 0x79, 0xbc, 0x25, 0xf4, 0xb5, 0xbe, 0xd2, 0xb9, 0xd9 };
const rfc5769_source4: wire.Source = .{ .ip4 = .{ .addr = .{ 192, 0, 2, 1 }, .port = 32853 } };
const rfc5769_source6: wire.Source = .{ .ip6 = .{
    .addr = .{ 0x20, 0x01, 0x0d, 0xb8, 0x12, 0x34, 0x56, 0x78, 0x00, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77 },
    .port = 32853,
} };

/// A Binding request with this body (whole attributes).
fn request(comptime body: []const u8) [20 + body.len]u8 {
    return [_]u8{ 0x00, 0x01, body.len >> 8, body.len & 0xff } ++ cookie ++ transaction ++ body[0..body.len].*;
}

fn expectDiscard(bytes: []const u8) !void {
    var out: [wire.max_response]u8 = undefined;
    try testing.expect(wire.respond(bytes, rfc5769_source4, &out) == .discard);
}

test "RFC 5769: the mapped address is encoded as published, for IPv4 and IPv6" {
    var out: [wire.max_response]u8 = undefined;
    const plain = request("");
    const v4 = wire.respond(&plain, rfc5769_source4, &out).success;
    try testing.expectEqualSlices(u8, &([_]u8{ 0x01, 0x01, 0x00, 0x0c } ++ cookie ++ transaction ++ rfc5769_xor_ip4), v4);
    const v6 = wire.respond(&plain, rfc5769_source6, &out).success;
    try testing.expectEqualSlices(u8, &([_]u8{ 0x01, 0x01, 0x00, 0x18 } ++ cookie ++ transaction ++ rfc5769_xor_ip6), v6);
}

test "RFC 5769: the sample request's FINGERPRINT is accepted, and one changed bit is not" {
    var out: [wire.max_response]u8 = undefined;
    // PRIORITY (0x0024) belongs to ICE, which this server does not speak: 420 naming it
    const answer = wire.respond(&rfc5769_request, rfc5769_source4, &out).unknown_attribute;
    try testing.expectEqualSlices(u8, &.{ 0x01, 0x11 }, answer[0..2]);
    try testing.expectEqualSlices(u8, &([_]u8{ 0x00, 0x09, 0x00, 0x15, 0, 0, 4, 20 } ++ "Unknown Attribute".* ++ [_]u8{ 0, 0, 0 }), answer[20..48]);
    try testing.expectEqualSlices(u8, &.{ 0x00, 0x0a, 0x00, 0x02, 0x00, 0x24, 0x00, 0x00 }, answer[48..56]);
    // asked with a FINGERPRINT, answered with a correct one
    try testing.expectEqualSlices(u8, &.{ 0x80, 0x28, 0x00, 0x04 }, answer[56..60]);
    try testing.expectEqual(wire.fingerprint(answer[0..56]), std.mem.readInt(u32, answer[60..64], .big));
    try testing.expectEqual(@as(usize, 64), answer.len);

    // A changed bit in the header or in any value is refused. One in an attribute's type or length can hide the
    // FINGERPRINT, which leaves a message without one: that may be answered, but never as a fingerprinted message.
    const attribute_headers = [_]usize{ 20, 40, 48, 60, 76, 100 };
    for (0..rfc5769_request.len * 8) |bit| {
        var spoiled = rfc5769_request;
        spoiled[bit / 8] ^= @as(u8, 1) << @intCast(bit % 8);
        const framing = for (attribute_headers) |start| {
            if (bit / 8 >= start and bit / 8 < start + 4) break true;
        } else false;
        if (!framing) try expectDiscard(&spoiled) else switch (wire.respond(&spoiled, rfc5769_source4, &out)) {
            .discard => {},
            .success, .unknown_attribute => |a| try testing.expect(!std.mem.eql(u8, &.{ 0x80, 0x28, 0x00, 0x04 }, a[a.len - 8 ..][0..4])),
        }
    }
}

test "an IPv4 client of an IPv6 socket is told its IPv4 address" {
    const mapped = wire.Source.fromIp6([_]u8{0} ** 10 ++ [_]u8{ 0xff, 0xff, 192, 0, 2, 1 }, 32853);
    try testing.expectEqual(rfc5769_source4, mapped);
    try testing.expectEqual(rfc5769_source6, wire.Source.fromIp6(rfc5769_source6.ip6.addr, 32853));
}

test "optional attributes are ignored and required ones are refused by name" {
    var out: [wire.max_response]u8 = undefined;
    const optional = request(&.{ 0x80, 0x22, 0x00, 0x01, 'x', 0, 0, 0, 0xc0, 0x57, 0x00, 0x00 });
    try testing.expect(wire.respond(&optional, rfc5769_source4, &out) == .success);
    const required = request(&.{ 0x00, 0x03, 0x00, 0x04, 0, 0, 0, 6, 0x7f, 0xff, 0x00, 0x00 });
    const answer = wire.respond(&required, rfc5769_source4, &out).unknown_attribute;
    try testing.expectEqualSlices(u8, &.{ 0x00, 0x0a, 0x00, 0x04, 0x00, 0x03, 0x7f, 0xff }, answer[48..56]);
    // what follows MESSAGE-INTEGRITY is not read
    const after = request(&([_]u8{ 0x00, 0x08, 0x00, 0x14 } ++ [_]u8{0} ** 20 ++ [_]u8{ 0x7f, 0xff, 0x00, 0x00 }));
    try testing.expect(wire.respond(&after, rfc5769_source4, &out) == .success);
}

test "the fullest request of unknown attributes gets an answer that is smaller than itself" {
    var out: [wire.max_response]u8 = undefined;
    const full = request(&([_]u8{ 0x7f, 0xff, 0x00, 0x00 } ** ((wire.max_request - 20) / 4)));
    const answer = wire.respond(&full, rfc5769_source4, &out).unknown_attribute;
    try testing.expect(answer.len < full.len);
    try testing.expectEqual(answer.len - 20, std.mem.readInt(u16, answer[2..4], .big));
}

test "malformed messages and other kinds of message get no answer" {
    const good = request(&.{ 0x80, 0x22, 0x00, 0x04, 't', 'e', 's', 't' });
    for (0..good.len) |n| try expectDiscard(good[0..n]); // every truncation
    try expectDiscard(&(good ++ [_]u8{ 0, 0, 0, 0 })); // more bytes than the length says
    try expectDiscard(&request(&.{ 0x80, 0x22, 0x00, 0x05, 't', 'e', 's', 't' })); // runs past the end
    try expectDiscard(&request(&.{ 0x80, 0x22, 0xff, 0xff }));
    try expectDiscard(&request(&.{ 0x80, 0x28, 0x00, 0x04, 0, 0, 0, 0 })); // wrong FINGERPRINT
    for ([_][2]u8{ .{ 0x01, 0x01 }, .{ 0x01, 0x11 }, .{ 0x00, 0x11 }, .{ 0x00, 0x03 }, .{ 0x40, 0x01 } }) |kind| {
        var other = good; // a response, an error, an indication, Allocate, not STUN
        other[0..2].* = kind;
        try expectDiscard(&other);
    }
    var old = good; // an RFC 3489 client, without the magic cookie
    old[4] = 0;
    try expectDiscard(&old);
}

test "random datagrams never crash the server, and no answer is ever answered" {
    var prng = std.Random.DefaultPrng.init(0x5354554e);
    const random = prng.random();
    var answered: usize = 0;
    for (0..20_000) |_| {
        var bytes: [128]u8 = undefined;
        random.bytes(&bytes);
        const len = random.uintAtMost(usize, bytes.len / 4 - 5) * 4 + 20;
        bytes[0..2].* = .{ 0x00, 0x01 }; // a plausible header, so that the attribute loop is reached
        std.mem.writeInt(u16, bytes[2..4], @intCast(len - 20), .big);
        bytes[4..8].* = cookie;
        var at: usize = 20; // short attributes, so that several fit
        while (at + 4 <= len) : (at += 4) if (random.boolean()) std.mem.writeInt(u16, bytes[at + 2 ..][0..2], random.uintAtMost(u16, 9), .big);
        var out: [wire.max_response]u8 = undefined;
        const answer = switch (wire.respond(bytes[0..len], rfc5769_source4, &out)) {
            .discard => continue,
            .success, .unknown_attribute => |a| a,
        };
        answered += 1;
        try testing.expectEqualSlices(u8, bytes[8..20], answer[8..20]);
        try expectDiscard(answer);
    }
    try testing.expect(answered > 1000);
}

fn exchange(bind_to: []const u8) !void {
    var server = try server_mod.Server.init(try std.net.Address.parseIp(bind_to, 0));
    defer server.deinit();
    const address = try server.boundAddress();
    var stop: std.atomic.Value(bool) = .init(false);
    const thread = try std.Thread.spawn(.{}, serve, .{ &server, &stop });
    defer thread.join();
    defer stop.store(true, .release);

    const client = try posix.socket(address.any.family, posix.SOCK.DGRAM | posix.SOCK.CLOEXEC, posix.IPPROTO.UDP);
    defer posix.close(client);
    const patience: posix.timeval = .{ .sec = 10, .usec = 0 };
    try posix.setsockopt(client, posix.SOL.SOCKET, posix.SO.RCVTIMEO, std.mem.asBytes(&patience));
    try posix.connect(client, &address.any, address.getOsSockLen());
    var own: std.net.Address = undefined;
    var own_len: posix.socklen_t = @sizeOf(std.net.Address);
    try posix.getsockname(client, &own.any, &own_len);

    // noise first: the server must still be answering afterwards
    _ = try posix.send(client, "not STUN", 0);
    _ = try posix.send(client, &([_]u8{0xff} ** 2000), 0);
    const ask = request("");
    _ = try posix.send(client, &ask, 0);
    var buffer: [2048]u8 = undefined;
    const answer = buffer[0..try posix.recv(client, &buffer, 0)];

    // the answer carries the address the client itself sees
    var out: [wire.max_response]u8 = undefined;
    const source: wire.Source = if (own.any.family == posix.AF.INET)
        .{ .ip4 = .{ .addr = @bitCast(own.in.sa.addr), .port = own.getPort() } }
    else
        .{ .ip6 = .{ .addr = own.in6.sa.addr, .port = own.getPort() } };
    try testing.expectEqualSlices(u8, wire.respond(&ask, source, &out).success, answer);

    // a refused request is answered and recorded as an error, under the model's tags
    _ = try posix.send(client, &rfc5769_request, 0);
    const refused = buffer[0..try posix.recv(client, &buffer, 0)];
    try testing.expectEqualSlices(u8, &.{ 0x01, 0x11 }, refused[0..2]);
    try testing.expectEqual(@as(u32, 2), stun.stun_get_recv_count(server.session));
    try testing.expectEqual(@intFromEnum(stun.MessageType.binding_request), stun.stun_get_last_recv(server.session));
}

fn serve(server: *server_mod.Server, stop: *const std.atomic.Value(bool)) void {
    server.run(stop) catch |err| std.debug.panic("server stopped: {s}", .{@errorName(err)});
}

test "a client on 127.0.0.1 learns its own address over UDP" {
    try exchange("127.0.0.1");
}

test "a client on ::1 learns its own address over UDP" {
    exchange("::1") catch |err| switch (err) {
        error.AddressNotAvailable, error.AddressFamilyNotSupported => return error.SkipZigTest, // no IPv6 here
        else => return err,
    };
}
