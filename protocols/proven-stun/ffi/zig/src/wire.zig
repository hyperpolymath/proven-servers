// SPDX-License-Identifier: MPL-2.0
// Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
//
// wire.zig — the STUN messages of RFC 8489 that a Binding server reads and writes.
//
// Pure functions over byte slices: no socket, no allocation, no clock. `respond` is the whole
// decision of the server: a datagram and its source address in, the answer or silence out.

const std = @import("std");

pub const magic_cookie: u32 = 0x2112A442;
pub const header_len: usize = 20;
/// The largest datagram read. A longer one arrives cut short, so its length field no longer fits
/// and it is discarded.
pub const max_request: usize = 1500;
/// Room for the largest answer: a 420 that lists every attribute a 1500 byte request can hold.
pub const max_response: usize = 1024;

const binding_request: u16 = 0x0001;
const binding_success: u16 = 0x0101;
const binding_error: u16 = 0x0111;

const attr_mapped_address: u16 = 0x0001;
const attr_username: u16 = 0x0006;
const attr_message_integrity: u16 = 0x0008;
const attr_error_code: u16 = 0x0009;
const attr_unknown_attributes: u16 = 0x000A;
const attr_realm: u16 = 0x0014;
const attr_nonce: u16 = 0x0015;
const attr_message_integrity_sha256: u16 = 0x001C;
const attr_password_algorithm: u16 = 0x001D;
const attr_userhash: u16 = 0x001E;
const attr_xor_mapped_address: u16 = 0x0020;
const attr_fingerprint: u16 = 0x8028;

const fingerprint_xor: u32 = 0x5354554E;

/// The address a request came from, as the answer reports it.
pub const Source = union(enum) {
    ip4: struct { addr: [4]u8, port: u16 },
    ip6: struct { addr: [16]u8, port: u16 },

    /// An IPv4 client of an IPv6 socket shows as ::ffff:a.b.c.d; it is told its IPv4 address.
    pub fn fromIp6(addr: [16]u8, port: u16) Source {
        const mapped = [_]u8{0} ** 10 ++ [_]u8{ 0xff, 0xff };
        if (std.mem.eql(u8, addr[0..12], &mapped)) return .{ .ip4 = .{ .addr = addr[12..16].*, .port = port } };
        return .{ .ip6 = .{ .addr = addr, .port = port } };
    }
};

/// What the server does with one datagram.
pub const Answer = union(enum) {
    /// Not a well formed Binding request: no answer.
    discard,
    /// A success response carrying the source address.
    success: []const u8,
    /// A 420 response naming the attributes the server does not understand.
    unknown_attribute: []const u8,
};

fn get16(b: []const u8, at: usize) u16 {
    return std.mem.readInt(u16, b[at..][0..2], .big);
}

fn get32(b: []const u8, at: usize) u32 {
    return std.mem.readInt(u32, b[at..][0..4], .big);
}

/// The attributes a Binding server knows the meaning of. The credential attributes are known but not
/// checked: this usage has no authentication, and no answer claims that they were verified.
fn understood(attr: u16) bool {
    return switch (attr) {
        attr_mapped_address,
        attr_username,
        attr_message_integrity,
        attr_error_code,
        attr_unknown_attributes,
        attr_realm,
        attr_nonce,
        attr_message_integrity_sha256,
        attr_password_algorithm,
        attr_userhash,
        attr_xor_mapped_address,
        => true,
        else => attr >= 0x8000, // comprehension-optional: ignored when unknown
    };
}

/// The FINGERPRINT value for a message whose FINGERPRINT attribute starts at `before.len`.
/// The length field in `before` must already count that attribute.
pub fn fingerprint(before: []const u8) u32 {
    return std.hash.Crc32.hash(before) ^ fingerprint_xor;
}

const Writer = struct {
    out: []u8,
    len: usize = header_len,

    fn init(out: []u8, kind: u16, transaction: *const [12]u8) Writer {
        std.mem.writeInt(u16, out[0..2], kind, .big);
        std.mem.writeInt(u32, out[4..8], magic_cookie, .big);
        @memcpy(out[8..20], transaction);
        return .{ .out = out };
    }

    /// Append an attribute header; the caller fills the returned value.
    fn attribute(w: *Writer, kind: u16, len: usize) []u8 {
        std.mem.writeInt(u16, w.out[w.len..][0..2], kind, .big);
        std.mem.writeInt(u16, w.out[w.len + 2 ..][0..2], @intCast(len), .big);
        const value = w.out[w.len + 4 ..][0..len];
        const padded = std.mem.alignForward(usize, len, 4);
        @memset(w.out[w.len + 4 + len ..][0 .. padded - len], 0);
        w.len += 4 + padded;
        return value;
    }

    fn finish(w: *Writer, with_fingerprint: bool) []const u8 {
        const total = w.len + if (with_fingerprint) @as(usize, 8) else 0;
        std.mem.writeInt(u16, w.out[2..4], @intCast(total - header_len), .big);
        if (with_fingerprint) {
            const crc = fingerprint(w.out[0..w.len]);
            std.mem.writeInt(u32, w.attribute(attr_fingerprint, 4)[0..4], crc, .big);
        }
        return w.out[0..w.len];
    }
};

fn writeXorMapped(w: *Writer, source: Source, transaction: *const [12]u8) void {
    var mask: [16]u8 = undefined;
    std.mem.writeInt(u32, mask[0..4], magic_cookie, .big);
    @memcpy(mask[4..16], transaction);
    switch (source) {
        inline else => |s, family| {
            const value = w.attribute(attr_xor_mapped_address, 4 + s.addr.len);
            value[0] = 0;
            value[1] = if (family == .ip4) 1 else 2;
            std.mem.writeInt(u16, value[2..4], s.port ^ @as(u16, magic_cookie >> 16), .big);
            for (s.addr, value[4..], mask[0..s.addr.len]) |a, *v, m| v.* = a ^ m;
        },
    }
}

/// Decide the answer to one datagram. Anything that is not a well formed Binding request gets none
/// (RFC 8489 section 6.3), so two servers can never keep answering each other.
pub fn respond(request: []const u8, source: Source, out: *[max_response]u8) Answer {
    if (request.len < header_len or request.len > max_request) return .discard;
    if (get16(request, 0) != binding_request) return .discard;
    if (get32(request, 4) != magic_cookie) return .discard;
    const body: usize = get16(request, 2);
    if (body % 4 != 0 or body != request.len - header_len) return .discard;
    const transaction = request[8..20];

    var unknown: [max_request / 4]u16 = undefined;
    var unknown_len: usize = 0;
    var has_fingerprint = false;
    var after_integrity = false;
    var at: usize = header_len;
    while (at < request.len) {
        if (has_fingerprint) return .discard; // FINGERPRINT must be the last attribute
        // `at` and the total are multiples of 4, so the 4 byte attribute header is there
        const kind = get16(request, at);
        const len: usize = get16(request, at + 2);
        const next = at + 4 + std.mem.alignForward(usize, len, 4);
        if (next > request.len) return .discard;
        if (kind == attr_fingerprint) {
            if (len != 4 or get32(request, at + 4) != fingerprint(request[0..at])) return .discard;
            has_fingerprint = true;
        } else if (kind == attr_message_integrity or kind == attr_message_integrity_sha256) {
            after_integrity = true;
        } else if (!after_integrity and !understood(kind)) { // what follows the integrity is ignored
            unknown[unknown_len] = kind;
            unknown_len += 1;
        }
        at = next;
    }

    if (unknown_len > 0) {
        var w = Writer.init(out, binding_error, transaction);
        const reason = "Unknown Attribute";
        const value = w.attribute(attr_error_code, 4 + reason.len);
        value[0..4].* = .{ 0, 0, 4, 20 };
        @memcpy(value[4..], reason);
        const list = w.attribute(attr_unknown_attributes, 2 * unknown_len);
        for (unknown[0..unknown_len], 0..) |kind, i| std.mem.writeInt(u16, list[2 * i ..][0..2], kind, .big);
        return .{ .unknown_attribute = w.finish(has_fingerprint) };
    }
    var w = Writer.init(out, binding_success, transaction);
    writeXorMapped(&w, source, transaction);
    return .{ .success = w.finish(has_fingerprint) };
}
