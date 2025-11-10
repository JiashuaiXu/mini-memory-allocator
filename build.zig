const std = @import("std");

// 注意：此构建文件适用于 Zig 0.11+
// 如果遇到兼容性问题，可以直接使用：
//   zig run src/main.zig
//   zig test src/allocator.zig

pub fn build(b: *std.Build) void {
    // 对于 Zig 0.15，我们使用更简单的方法
    // 直接编译和运行
    const exe = b.addExecutable(.{
        .name = "mini-memory-allocator",
    });
    
    // 添加源文件
    exe.addAnonymousModule("main", .{
        .root_source_file = b.path("src/main.zig"),
    });
    
    // 或者直接设置根源文件（如果API支持）
    // 如果上面的方法不行，请使用 zig run src/main.zig

    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    const run_step = b.step("run", "运行程序");
    run_step.dependOn(&run_cmd.step);
}
