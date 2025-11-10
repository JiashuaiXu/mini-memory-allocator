# 构建说明

由于 Zig 0.15 的构建 API 有较大变化，如果 `zig build` 命令遇到问题，可以使用以下替代方法：

## 直接运行

```bash
# 运行主程序
zig run src/main.zig

# 运行测试
zig test src/allocator.zig
```

## 编译

```bash
# 编译可执行文件
zig build-exe src/main.zig -o mini-memory-allocator

# 运行
./mini-memory-allocator
```

## 修复构建文件

如果您的 Zig 版本是 0.11-0.14，可以使用以下构建文件：

```zig
const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const exe = b.addExecutable(.{
        .name = "mini-memory-allocator",
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = b.step("run", "运行程序");
    run_step.dependOn(&run_cmd.step);

    const tests = b.addTest(.{
        .root_source_file = b.path("src/allocator.zig"),
        .target = target,
        .optimize = optimize,
    });

    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "运行测试");
    test_step.dependOn(&run_tests.step);
}
```

对于 Zig 0.15+，构建 API 仍在变化中，建议直接使用 `zig run` 和 `zig test` 命令。

