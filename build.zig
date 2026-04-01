const std = @import("std");
const Module = std.Build.Module;
const Build = std.Build;
const Run = std.Build.Step.Run;

fn configure_heys_tests(
    b: *std.Build,
) *Run {
    const heys_test_module = b.createModule(.{
        .root_source_file = b.path("src/heys/heys.zig"),
        .target = b.graph.host, // run tests on host... as if we target any other platform...
    });
    heys_test_module.addAssemblyFile(b.path("src/heys/heys.s"));

    const heys_test = b.addTest(.{ .root_module = heys_test_module });
    const heys_test_run = b.addRunArtifact(heys_test);

    if (b.args) |args| {
        heys_test_run.addArgs(args);
    }

    return heys_test_run;
}

fn configure_main_module(b: *Build) *Module {
    const module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
    });
    // add a run step to easily run the main app

    // depends on heys module
    module.addImport("heys", b.modules.get("heys").?);
    module.addImport("da", b.modules.get("da").?);
    module.addImport("display", b.modules.get("display").?);

    return module;
}

fn configure_heys_module(b: *Build) *Module {
    // addModule to make it public
    const module = b.addModule(
        "heys",
        .{
            .root_source_file = b.path("src/heys/heys.zig"),
        },
    );
    module.addAssemblyFile(b.path("src/heys/heys.s"));

    return module;
}

fn configure_da_module(b: *Build) *Module {
    const module_root_src = b.path("src/da.zig");
    const module = b.addModule(
        "da",
        .{
            .root_source_file = module_root_src,
            .link_libc = true,
        },
    );

    // depends on heys module
    module.addImport("heys", b.modules.get("heys").?);
    // and display module
    module.addImport("display", b.modules.get("display").?);

    return module;
}
fn configure_display_module(b: *Build) *Module {
    const module_root_src = b.path("src/display.zig");
    const module = b.addModule(
        "display",
        .{
            .root_source_file = module_root_src,
            .link_libc = true,
        },
    );

    // depends on heys module
    module.addImport("heys", b.modules.get("heys").?);

    return module;
}

pub fn build(b: *Build) void {
    // const target = b.standardTargetOptions(.{});
    _ = configure_heys_module(b);
    _ = configure_display_module(b);
    const da_module = configure_da_module(b);
    const main_module = configure_main_module(b);

    // Target whatever the build was requested to target
    const build_target = b.standardTargetOptions(.{});
    main_module.resolved_target = build_target;

    const main_mod_compile = b.addExecutable(.{
        .name = "main",
        .root_module = main_module,
    });

    const main_install_artifact = b.addInstallArtifact(main_mod_compile, .{});
    b.getInstallStep().dependOn(&main_install_artifact.step);
    const main_mod_run_artifact = b.addRunArtifact(main_mod_compile);

    // Pass commandline arguments to the run step target
    if (b.args) |args| {
        main_mod_run_artifact.addArgs(args);
    }
    const run_main_mod_step = b.step("run", "Run the main module");

    run_main_mod_step.dependOn(&main_mod_run_artifact.step);
    b.getInstallStep().dependOn(&main_mod_compile.step);

    // MARK: tests
    const test_step = b.step("test", "Run tests");
    const heys_test_step = configure_heys_tests(b);
    const da_test_step = blk: {
        da_module.resolved_target = build_target;
        const da_test = b.addTest(.{
            .root_module = da_module,
        });
        const da_test_run = b.addRunArtifact(da_test);
        break :blk da_test_run;
    };
    test_step.dependOn(&heys_test_step.step);
    test_step.dependOn(&da_test_step.step);
}
