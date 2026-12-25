// SPDX-License-Identifier: MPL-2.0
// Copyright (c) Jonathan D.A. Jewell <j.d.a.jewell@open.ac.uk>
//
// build.zig: Build recipe for the proven-agentic FFI shared library.
// Produces libagentic_ffi.so / .dylib / .dll for consumption by the
// zig triple adapter and any other language binding.

const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // --- Shared library (for FFI consumers) ---
    const lib = b.addLibrary(.{
        .name = "agentic_ffi",
        .linkage = .dynamic,
        .root_module = b.createModule(.{
            .root_source_file = b.path("agentic_ffi.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    b.installArtifact(lib);

    // --- Static library (for embedding) ---
    const static_lib = b.addLibrary(.{
        .name = "agentic_ffi",
        .linkage = .static,
        .root_module = b.createModule(.{
            .root_source_file = b.path("agentic_ffi.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    b.installArtifact(static_lib);

    // --- C header generation ---
    const install_header = b.addInstallHeaderFile(
        b.path("agentic_ffi.h"),
        "agentic_ffi.h",
    );
    b.getInstallStep().dependOn(&install_header.step);

    // --- Tests ---
    const unit_tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("agentic_ffi.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const run_tests = b.addRunArtifact(unit_tests);
    const test_step = b.step("test", "Run FFI unit tests");
    test_step.dependOn(&run_tests.step);
}
