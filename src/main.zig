const std = @import("std");
const MiniAllocator = @import("allocator.zig").MiniAllocator;

/// 主程序入口
/// 演示内存分配器的使用
pub fn main() !void {
    std.debug.print("=== Zig 内存分配器演示 ===\n\n", .{});

    // 创建一个 2KB 的内存池
    var buffer: [2048]u8 = undefined;
    var allocator = MiniAllocator.init(&buffer);

    // 打印初始状态
    std.debug.print("1. 初始化分配器（2KB 缓冲区）\n", .{});
    allocator.printLayout();

    // 示例 1: 基本分配和释放
    std.debug.print("2. 基本分配和释放\n", .{});
    demoBasicAllocation(&allocator);

    // 示例 2: 内存对齐
    std.debug.print("3. 内存对齐演示\n", .{});
    demoAlignment(&allocator);

    // 示例 3: 块合并
    std.debug.print("4. 块合并演示\n", .{});
    demoBlockMerging(&allocator);

    // 示例 4: 使用标准分配器接口
    std.debug.print("5. 使用 Zig 标准分配器接口\n", .{});
    demoStandardAllocator(&allocator);

    // 示例 5: 堆栈对比
    std.debug.print("6. 堆栈对比演示\n", .{});
    demoStackVsHeap();

    std.debug.print("=== 演示完成 ===\n", .{});
}

/// 演示基本的内存分配和释放
fn demoBasicAllocation(allocator: *MiniAllocator) void {
    std.debug.print("分配 3 个内存块...\n", .{});

    const ptr1 = allocator.alloc(64, 8) orelse {
        std.debug.print("分配失败！\n", .{});
        return;
    };
    std.debug.print("  分配块 1: {} 字节, 地址: 0x{x}\n", .{ 64, @intFromPtr(ptr1) });

    const ptr2 = allocator.alloc(128, 8) orelse {
        std.debug.print("分配失败！\n", .{});
        return;
    };
    std.debug.print("  分配块 2: {} 字节, 地址: 0x{x}\n", .{ 128, @intFromPtr(ptr2) });

    const ptr3 = allocator.alloc(32, 8) orelse {
        std.debug.print("分配失败！\n", .{});
        return;
    };
    std.debug.print("  分配块 3: {} 字节, 地址: 0x{x}\n", .{ 32, @intFromPtr(ptr3) });

    allocator.printLayout();

    std.debug.print("释放所有块...\n", .{});
    allocator.free(ptr1);
    allocator.free(ptr2);
    allocator.free(ptr3);

    allocator.printLayout();
    std.debug.print("\n", .{});
}

/// 演示内存对齐
fn demoAlignment(allocator: *MiniAllocator) void {
    std.debug.print("测试不同对齐要求...\n", .{});

    const alignments = [_]u29{ 1, 2, 4, 8, 16, 32 };
    var ptrs: [alignments.len]?[*]u8 = undefined;

    for (alignments, 0..) |alignment, i| {
        ptrs[i] = allocator.alloc(16, alignment);
        if (ptrs[i]) |ptr| {
            const addr = @intFromPtr(ptr);
            const is_aligned = addr % alignment == 0;
            std.debug.print("  对齐 {}: 地址=0x{x}, 对齐检查={}\n", .{ alignment, addr, is_aligned });
        }
    }

    // 释放所有
    for (ptrs) |ptr| {
        if (ptr) |p| {
            allocator.free(p);
        }
    }

    std.debug.print("\n", .{});
}

/// 演示块合并
fn demoBlockMerging(allocator: *MiniAllocator) void {
    std.debug.print("分配 3 个连续块...\n", .{});

    const ptr1 = allocator.alloc(64, 8) orelse return;
    const ptr2 = allocator.alloc(64, 8) orelse return;
    const ptr3 = allocator.alloc(64, 8) orelse return;

    const stats_before = allocator.getStats();
    std.debug.print("释放前: {} 个块\n", .{stats_before.block_count});

    // 按顺序释放，应该能合并
    std.debug.print("按顺序释放...\n", .{});
    allocator.free(ptr1);
    allocator.free(ptr2);
    allocator.free(ptr3);

    const stats_after = allocator.getStats();
    std.debug.print("释放后: {} 个块（应该更少，因为合并了）\n", .{stats_after.block_count});

    // 验证可以分配一个大块
    const large_ptr = allocator.alloc(200, 8) orelse {
        std.debug.print("无法分配大块（可能合并失败）\n", .{});
        return;
    };
    std.debug.print("成功分配大块: {} 字节\n", .{200});
    allocator.free(large_ptr);

    std.debug.print("\n", .{});
}

/// 演示使用 Zig 标准分配器接口
fn demoStandardAllocator(allocator: *MiniAllocator) void {
    const std_allocator = allocator.allocator();

    // 使用标准接口分配
    const slice = std_allocator.alloc(u32, 10) catch {
        std.debug.print("分配失败！\n", .{});
        return;
    };
    defer std_allocator.free(slice);

    std.debug.print("使用标准接口分配了 {} 个 u32 ({} 字节)\n", .{ slice.len, slice.len * @sizeOf(u32) });

    // 初始化数据
    for (slice, 0..) |*item, i| {
        item.* = @intCast(u32, i * 2);
    }

    std.debug.print("数据: ", .{});
    for (slice) |item| {
        std.debug.print("{} ", .{item});
    }
    std.debug.print("\n\n", .{});
}

/// 演示堆栈的区别
fn demoStackVsHeap() void {
    std.debug.print("=== 堆栈对比 ===\n", .{});

    // 栈分配：自动管理，函数返回时自动释放
    {
        var stack_array: [100]u8 = undefined;
        std.debug.print("栈分配: 100 字节数组，地址: 0x{x}\n", .{@intFromPtr(&stack_array)});
        std.debug.print("  - 自动管理，函数结束时自动释放\n", .{});
        std.debug.print("  - 大小固定，编译时确定\n", .{});
        std.debug.print("  - 速度快，但空间有限\n", .{});
    } // stack_array 在这里自动释放

    // 堆分配：需要手动管理
    {
        var heap_buffer: [1024]u8 = undefined;
        var heap_allocator = MiniAllocator.init(&heap_buffer);
        const heap_ptr = heap_allocator.alloc(100, 8) orelse {
            std.debug.print("堆分配失败！\n", .{});
            return;
        };
        defer heap_allocator.free(heap_ptr);

        std.debug.print("堆分配: 100 字节，地址: 0x{x}\n", .{@intFromPtr(heap_ptr)});
        std.debug.print("  - 手动管理，需要调用 free\n", .{});
        std.debug.print("  - 大小灵活，运行时确定\n", .{});
        std.debug.print("  - 速度稍慢，但空间灵活\n", .{});
    } // heap_ptr 在这里通过 defer 释放

    std.debug.print("\n", .{});
}

