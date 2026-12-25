// SPDX-License-Identifier: MPL-2.0
// Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
//
// server.zig — a STUN Binding server on one UDP socket.
//
// Each datagram is judged by wire.respond. What was received and sent is recorded through the
// package's own session functions (stun.zig), under the message tags of the Idris2 model, so the
// counters a caller reads describe real traffic.

const std = @import("std");
const stun = @import("stun");
pub const wire = @import("wire.zig");
const posix = std.posix;

pub const Server = struct {
    socket: posix.socket_t,
    session: c_int,

    pub const InitError = error{NoSession} || posix.SocketError || posix.BindError || posix.SetSockOptError;

    pub fn init(address: std.net.Address) InitError!Server {
        const socket = try posix.socket(address.any.family, posix.SOCK.DGRAM | posix.SOCK.CLOEXEC, posix.IPPROTO.UDP);
        errdefer posix.close(socket);
        // Wake up regularly so that `run` sees a stop request.
        const wait: posix.timeval = .{ .sec = 0, .usec = 200_000 };
        try posix.setsockopt(socket, posix.SOL.SOCKET, posix.SO.RCVTIMEO, std.mem.asBytes(&wait));
        try posix.bind(socket, &address.any, address.getOsSockLen());
        const session = stun.stun_create(@intFromEnum(stun.TransportProtocol.udp));
        if (session < 0) return error.NoSession;
        return .{ .socket = socket, .session = session };
    }

    pub fn deinit(self: *Server) void {
        stun.stun_destroy(self.session);
        posix.close(self.socket);
    }

    /// The bound address, with the port the system chose when 0 was asked for.
    pub fn boundAddress(self: *const Server) posix.GetSockNameError!std.net.Address {
        var address: std.net.Address = undefined;
        var len: posix.socklen_t = @sizeOf(std.net.Address);
        try posix.getsockname(self.socket, &address.any, &len);
        return address;
    }

    /// Read and answer at most one datagram; returns when none arrives in the wait time.
    /// A source that cannot be answered is skipped: one client must not stop the server.
    pub fn serveOne(self: *Server) posix.RecvFromError!void {
        var request: [wire.max_request]u8 = undefined;
        var from: std.net.Address = undefined;
        var from_len: posix.socklen_t = @sizeOf(std.net.Address);
        const n = posix.recvfrom(self.socket, &request, 0, &from.any, &from_len) catch |err| switch (err) {
            error.WouldBlock, error.ConnectionRefused => return,
            else => return err,
        };
        const source: wire.Source = switch (from.any.family) {
            posix.AF.INET => .{ .ip4 = .{ .addr = std.mem.toBytes(from.in.sa.addr), .port = from.getPort() } },
            posix.AF.INET6 => .fromIp6(from.in6.sa.addr, from.getPort()),
            else => return,
        };
        var out: [wire.max_response]u8 = undefined;
        const response, const tag: stun.MessageType = switch (wire.respond(request[0..n], source, &out)) {
            .discard => return,
            .success => |bytes| .{ bytes, .binding_response },
            .unknown_attribute => |bytes| .{ bytes, .binding_error },
        };
        _ = stun.stun_receive_message(self.session, @intFromEnum(stun.MessageType.binding_request));
        _ = posix.sendto(self.socket, response, 0, &from.any, from_len) catch return;
        _ = stun.stun_send_message(self.session, @intFromEnum(tag));
    }

    pub fn run(self: *Server, stop: *const std.atomic.Value(bool)) posix.RecvFromError!void {
        while (!stop.load(.acquire)) try self.serveOne();
    }
};
