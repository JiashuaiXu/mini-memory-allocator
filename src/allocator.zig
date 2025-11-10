//! Mini 内存分配器实现
//! 
//! 这是一个简单的内存分配器，用于学习 Zig 和底层内存管理。
//! 实现了基本的 First-Fit 分配算法，支持内存对齐和块合并。

const std = @import("std");

/// 内存块头部信息
/// 每个分配的内存块前面都有一个 BlockHeader
const BlockHeader = struct {
    size: usize,        // 块大小（不包括头部）
    is_free: bool,      // 是否空闲
    next: ?*BlockHeader, // 指向下一个块（用于链表遍历）

    /// 获取块的总大小（包括头部）
    fn totalSize(self: *const BlockHeader) usize {
        return @sizeOf(BlockHeader) + self.size;
    }

    /// 获取块的数据部分指针
    fn dataPtr(self: *BlockHeader) [*]u8 {
        return @ptrCast([*]u8, self + 1);
    }

    /// 从数据指针获取块头部
    /// 注意：数据指针必须是之前通过 alloc 分配的，且 BlockHeader 在其前面
    fn fromDataPtr(ptr: [*]u8) *BlockHeader {
        // BlockHeader 直接在对齐的数据指针之前
        return @ptrCast(*BlockHeader, ptr - @sizeOf(BlockHeader));
    }
};

/// Mini 内存分配器
/// 
/// 这是一个简单的堆分配器，从预分配的缓冲区中分配内存。
/// 使用 First-Fit 算法：找到第一个足够大的空闲块。
pub const MiniAllocator = struct {
    buffer: []u8,              // 预分配的缓冲区
    first_block: ?*BlockHeader, // 第一个内存块的指针

    /// 初始化分配器
    /// 
    /// 参数:
    ///   buffer: 用于分配的内存缓冲区
    /// 
    /// 注意: buffer 必须足够大以容纳至少一个 BlockHeader
    pub fn init(buffer: []u8) MiniAllocator {
        std.debug.assert(buffer.len >= @sizeOf(BlockHeader));

        // 将整个缓冲区初始化为一个大的空闲块
        const header = @ptrCast(*BlockHeader, buffer.ptr);
        header.* = BlockHeader{
            .size = buffer.len - @sizeOf(BlockHeader),
            .is_free = true,
            .next = null,
        };

        return MiniAllocator{
            .buffer = buffer,
            .first_block = header,
        };
    }

    /// 分配内存
    /// 
    /// 参数:
    ///   self: 分配器实例
    ///   len: 需要分配的字节数
    ///   alignment: 内存对齐要求（必须是 2 的幂）
    /// 
    /// 返回:
    ///   指向分配内存的指针，如果分配失败返回 null
    pub fn alloc(self: *MiniAllocator, len: usize, alignment: u29) ?[*]u8 {
        // 确保对齐是 2 的幂
        std.debug.assert(std.math.isPowerOfTwo(alignment));

        // 计算实际需要的空间：
        // 1. BlockHeader 大小（需要对齐到最大对齐要求）
        // 2. 对齐填充（最坏情况是 alignment - 1）
        // 3. 数据大小
        const header_align = @max(alignment, @alignOf(BlockHeader));
        const needed_size = @sizeOf(BlockHeader) + len + header_align - 1;

        // 使用 First-Fit 算法查找空闲块
        var current = self.first_block;
        while (current) |block| : (current = block.next) {
            if (!block.is_free) continue;

            // 检查块是否足够大
            if (block.size < needed_size) continue;

            // 计算对齐后的数据指针位置
            // 我们将 BlockHeader 放在对齐后的数据指针之前
            const raw_data_ptr = block.dataPtr();
            
            // 计算 BlockHeader 应该放置的位置（在对齐的数据指针之前）
            // 首先计算对齐后的数据指针
            const raw_addr = @intFromPtr(raw_data_ptr);
            const aligned_data_addr = (raw_addr + alignment - 1) & ~(alignment - 1);
            const aligned_data_ptr = @ptrFromInt([*]u8, aligned_data_addr);
            
            // BlockHeader 放在对齐数据指针之前
            const header_addr = aligned_data_addr - @sizeOf(BlockHeader);
            const header_ptr = @ptrFromInt(*BlockHeader, header_addr);
            
            // 检查 BlockHeader 是否在块范围内
            const block_start = @intFromPtr(block);
            if (header_addr < block_start) continue; // 对齐导致头部超出块范围
            
            // 计算从块开始到对齐数据结束的总空间
            const total_used = @intFromPtr(aligned_data_ptr + len) - block_start;
            if (block.size + @sizeOf(BlockHeader) < total_used) continue;

            // 设置新的块头部（在对齐数据之前）
            header_ptr.* = BlockHeader{
                .size = len,
                .is_free = false,
                .next = null,
            };

            // 处理前面的空间（如果 BlockHeader 不在原始块头部）
            var prev_block: ?*BlockHeader = null;
            var current_for_prev = self.first_block;
            while (current_for_prev) |b| : (current_for_prev = b.next) {
                if (b.next == block) {
                    prev_block = b;
                    break;
                }
            }

            if (header_addr > block_start) {
                // 前面的空间创建一个小的空闲块（如果足够大）
                const front_size = header_addr - block_start - @sizeOf(BlockHeader);
                if (front_size > @sizeOf(BlockHeader) + 8) {
                    const front_header = @ptrFromInt(*BlockHeader, block_start);
                    front_header.* = BlockHeader{
                        .size = front_size,
                        .is_free = true,
                        .next = header_ptr,
                    };
                    if (prev_block) |prev| {
                        prev.next = front_header;
                    } else {
                        self.first_block = front_header;
                    }
                } else {
                    // 前面空间太小，直接连接到新块
                    if (prev_block) |prev| {
                        prev.next = header_ptr;
                    } else {
                        self.first_block = header_ptr;
                    }
                }
            } else {
                // BlockHeader 在原始块头部，更新链表
                if (prev_block) |prev| {
                    prev.next = header_ptr;
                } else {
                    self.first_block = header_ptr;
                }
            }

            // 如果后面还有空间，创建新的空闲块
            const remaining_start = @intFromPtr(aligned_data_ptr + len);
            const block_end = block_start + block.totalSize();
            if (block_end > remaining_start + @sizeOf(BlockHeader) + 8) {
                const remaining_header = @ptrFromInt(*BlockHeader, remaining_start);
                remaining_header.* = BlockHeader{
                    .size = block_end - remaining_start - @sizeOf(BlockHeader),
                    .is_free = true,
                    .next = block.next,
                };
                header_ptr.next = remaining_header;
            } else {
                header_ptr.next = block.next;
            }

            return aligned_data_ptr;
        }

        // 没有找到合适的空闲块
        return null;
    }

    /// 释放内存
    /// 
    /// 参数:
    ///   self: 分配器实例
    ///   ptr: 要释放的内存指针（必须是之前通过 alloc 分配的）
    pub fn free(self: *MiniAllocator, ptr: [*]u8) void {
        const block = BlockHeader.fromDataPtr(ptr);
        
        // 安全检查：确保指针在缓冲区范围内
        const buffer_start = @intFromPtr(self.buffer.ptr);
        const buffer_end = buffer_start + self.buffer.len;
        const block_start = @intFromPtr(block);
        
        if (block_start < buffer_start or block_start >= buffer_end) {
            std.debug.panic("Invalid pointer: not in buffer range", .{});
        }

        // 标记为空闲
        block.is_free = true;

        // 尝试合并相邻的空闲块
        self.mergeFreeBlocks();
    }

    /// 合并相邻的空闲块
    /// 这有助于减少内存碎片
    fn mergeFreeBlocks(self: *MiniAllocator) void {
        var current = self.first_block;
        while (current) |block| {
            if (!block.is_free) {
                current = block.next;
                continue;
            }

            // 检查下一个块是否也是空闲的，并且是相邻的
            if (block.next) |next| {
                const current_end = @intFromPtr(block) + block.totalSize();
                const next_start = @intFromPtr(next);

                // 如果下一个块紧邻当前块，且也是空闲的，则合并
                if (current_end == next_start and next.is_free) {
                    block.size += next.totalSize();
                    block.next = next.next;
                    // 继续检查，因为合并后可能还能继续合并
                    continue;
                }
            }

            current = block.next;
        }
    }

    /// 打印内存布局（用于调试）
    pub fn printLayout(self: *const MiniAllocator) void {
        std.debug.print("\n=== 内存布局 ===\n", .{});
        std.debug.print("缓冲区大小: {} 字节\n", .{self.buffer.len});
        std.debug.print("缓冲区地址: 0x{x}\n\n", .{@intFromPtr(self.buffer.ptr)});

        var current = self.first_block;
        var index: usize = 0;
        var total_used: usize = 0;
        var total_free: usize = 0;

        while (current) |block| : (current = block.next) {
            const block_addr = @intFromPtr(block);
            const status = if (block.is_free) "空闲" else "使用中";
            const size = block.size;
            const total = block.totalSize();

            std.debug.print("块 {}: 地址=0x{x}, 大小={} 字节, 总大小={} 字节, 状态={s}\n", 
                .{ index, block_addr, size, total, status });

            if (block.is_free) {
                total_free += total;
            } else {
                total_used += total;
            }

            index += 1;
        }

        std.debug.print("\n总计: 使用={} 字节, 空闲={} 字节\n", .{ total_used, total_free });
        std.debug.print("================\n\n", .{});
    }

    /// 获取统计信息
    pub fn getStats(self: *const MiniAllocator) struct {
        total_bytes: usize,
        used_bytes: usize,
        free_bytes: usize,
        block_count: usize,
    } {
        var stats = struct {
            total_bytes: usize,
            used_bytes: usize,
            free_bytes: usize,
            block_count: usize,
        }{
            .total_bytes = self.buffer.len,
            .used_bytes = 0,
            .free_bytes = 0,
            .block_count = 0,
        };

        var current = self.first_block;
        while (current) |block| : (current = block.next) {
            stats.block_count += 1;
            const total = block.totalSize();
            if (block.is_free) {
                stats.free_bytes += total;
            } else {
                stats.used_bytes += total;
            }
        }

        return stats;
    }
};

// 实现 Zig 标准分配器接口
pub fn allocator(self: *MiniAllocator) std.mem.Allocator {
    return .{
        .ptr = self,
        .vtable = &.{
            .alloc = allocFn,
            .resize = resizeFn,
            .free = freeFn,
        },
    };
}

fn allocFn(ctx: *anyopaque, len: usize, log2_align: u8, return_address: usize) ?[*]u8 {
    _ = return_address;
    const self: *MiniAllocator = @ptrCast(*MiniAllocator, @alignCast(@alignOf(*MiniAllocator), ctx));
    const alignment: u29 = @as(u29, 1) << @intCast(u5, log2_align);
    return self.alloc(len, alignment);
}

fn resizeFn(ctx: *anyopaque, buf: []u8, log2_align: u8, new_len: usize, return_address: usize) bool {
    _ = return_address;
    _ = log2_align;
    const self: *MiniAllocator = @ptrCast(*MiniAllocator, @alignCast(@alignOf(*MiniAllocator), ctx));
    
    // 简化实现：不支持 resize，总是返回 false
    _ = self;
    _ = buf;
    _ = new_len;
    return false;
}

fn freeFn(ctx: *anyopaque, buf: []u8, log2_align: u8, return_address: usize) void {
    _ = return_address;
    _ = log2_align;
    const self: *MiniAllocator = @ptrCast(*MiniAllocator, @alignCast(@alignOf(*MiniAllocator), ctx));
    self.free(buf.ptr);
}

// 单元测试
test "基本分配和释放" {
    var buffer: [1024]u8 = undefined;
    var allocator = MiniAllocator.init(&buffer);

    // 分配内存
    const ptr1 = try std.testing.expect(allocator.alloc(64, 8) != null);
    const ptr2 = try std.testing.expect(allocator.alloc(128, 8) != null);
    const ptr3 = try std.testing.expect(allocator.alloc(32, 8) != null);

    // 释放内存
    allocator.free(ptr1);
    allocator.free(ptr2);
    allocator.free(ptr3);

    // 验证可以重新分配
    const ptr4 = try std.testing.expect(allocator.alloc(200, 8) != null);
    allocator.free(ptr4);
}

test "内存对齐" {
    var buffer: [1024]u8 = undefined;
    var allocator = MiniAllocator.init(&buffer);

    // 测试不同对齐要求
    const ptr1 = try std.testing.expect(allocator.alloc(16, 1) != null);
    const ptr2 = try std.testing.expect(allocator.alloc(16, 2) != null);
    const ptr3 = try std.testing.expect(allocator.alloc(16, 4) != null);
    const ptr4 = try std.testing.expect(allocator.alloc(16, 8) != null);
    const ptr5 = try std.testing.expect(allocator.alloc(16, 16) != null);

    // 验证对齐
    try std.testing.expect(@intFromPtr(ptr1) % 1 == 0);
    try std.testing.expect(@intFromPtr(ptr2) % 2 == 0);
    try std.testing.expect(@intFromPtr(ptr3) % 4 == 0);
    try std.testing.expect(@intFromPtr(ptr4) % 8 == 0);
    try std.testing.expect(@intFromPtr(ptr5) % 16 == 0);

    allocator.free(ptr1);
    allocator.free(ptr2);
    allocator.free(ptr3);
    allocator.free(ptr4);
    allocator.free(ptr5);
}

test "块合并" {
    var buffer: [1024]u8 = undefined;
    var allocator = MiniAllocator.init(&buffer);

    // 分配几个块
    const ptr1 = try std.testing.expect(allocator.alloc(64, 8) != null);
    const ptr2 = try std.testing.expect(allocator.alloc(64, 8) != null);
    const ptr3 = try std.testing.expect(allocator.alloc(64, 8) != null);

    // 按顺序释放，应该能合并
    allocator.free(ptr1);
    allocator.free(ptr2);
    allocator.free(ptr3);

    // 验证可以分配一个大块
    const large_ptr = try std.testing.expect(allocator.alloc(200, 8) != null);
    allocator.free(large_ptr);
}

