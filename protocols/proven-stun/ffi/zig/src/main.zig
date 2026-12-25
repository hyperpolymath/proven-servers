// SPDX-License-Identifier: MPL-2.0
// Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
//
// proven-stun-server [ADDRESS [PORT]] — answer STUN Binding requests over UDP.
// The default is 127.0.0.1 port 3478; serving a network is an explicit choice of address.

const std = @import("std");
const Server = @import("server").Server;

const usage = "usage: proven-stun-server [ADDRESS [PORT]]   (default 127.0.0.1 3478)\n";

pub fn main() !u8 {
    var args = std.process.args();
    _ = args.skip();
    const host = args.next() orelse "127.0.0.1";
    const port_text = args.next() orelse "3478";
    const port = std.fmt.parseInt(u16, port_text, 10) catch return refuse();
    const address = std.net.Address.parseIp(host, port) catch return refuse();
    if (args.next() != null) return refuse();

    var server = Server.init(address) catch |err| {
        std.debug.print("proven-stun-server: cannot serve {f}: {s}\n", .{ address, @errorName(err) });
        return 1;
    };
    defer server.deinit();
    std.debug.print("proven-stun-server: listening on {f}\n", .{try server.boundAddress()});
    const never: std.atomic.Value(bool) = .init(false);
    try server.run(&never);
    return 0;
}

fn refuse() u8 {
    std.debug.print(usage, .{});
    return 2;
}
