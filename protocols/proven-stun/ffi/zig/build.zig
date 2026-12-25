// SPDX-License-Identifier: MPL-2.0
// Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
//
// Build configuration for proven-stun FFI.
//
// Produces both a C-ABI-compatible shared library (libproven_stun.so /
// libproven_stun.dylib / proven_stun.dll) and a static library
// (libproven_stun.a) from the same source.
//
// Build targets:
//   zig build         -- build shared + static libraries
//   zig build test    -- run FFI integration tests
//
// Requires Zig 0.15+ (uses the createModule / addLibrary API).

const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // -- Library source module --
    const lib_module = b.createModule(.{
        .root_source_file = b.path("src/stun.zig"),
        .target = target,
        .optimize = optimize,
    });

    // -- Shared library --
    const shared_lib = b.addLibrary(.{
        .name = "proven_stun",
        .root_module = lib_module,
        .linkage = .dynamic,
    });
    b.installArtifact(shared_lib);

    // -- Static library --
    const static_mod = b.createModule(.{
        .root_source_file = b.path("src/stun.zig"),
        .target = target,
        .optimize = optimize,
    });
    const static_lib = b.addLibrary(.{
        .name = "proven_stun",
        .root_module = static_mod,
        .linkage = .static,
    });
    b.installArtifact(static_lib);

    // -- Importable module for tests --
    const stun_module = b.createModule(.{
        .root_source_file = b.path("src/stun.zig"),
        .target = target,
        .optimize = optimize,
    });

    // -- Unit / integration tests --
    const test_module = b.createModule(.{
        .root_source_file = b.path("test/integration_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "stun", .module = stun_module },
        },
    });
    const tests = b.addTest(.{
        .root_module = test_module,
    });
    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "Run FFI unit tests");
    test_step.dependOn(&run_tests.step);

    // -- Binding server --
    const server_module = b.createModule(.{
        .root_source_file = b.path("src/server.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "stun", .module = stun_module }},
    });
    const server_exe = b.addExecutable(.{
        .name = "proven-stun-server",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "server", .module = server_module }},
        }),
    });
    b.installArtifact(server_exe);
    const server_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("test/server_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "stun", .module = stun_module },
            .{ .name = "server", .module = server_module },
        },
    }) });
    test_step.dependOn(&b.addRunArtifact(server_tests).step);
}
