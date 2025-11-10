# Zig 内存分配器教程

这是一个用 Zig 语言实现的简单内存分配器，旨在帮助理解底层内存管理、堆栈概念以及 Zig 编程。

## 📚 学习目标

通过这个项目，你将学习到：

1. **Zig 语言基础**
   - 内存管理接口
   - 指针操作
   - 结构体和联合体
   - 错误处理

2. **底层内存概念**
   - 堆（Heap）vs 栈（Stack）
   - 内存对齐（Alignment）
   - 内存布局
   - 指针和地址

3. **内存分配器原理**
   - 内存块管理
   - 分配算法（First-Fit）
   - 内存碎片问题
   - 释放和合并

## 🏗️ 项目结构

```
mini-memory-allocator/
├── README.md           # 本文件
├── build.zig          # Zig 构建配置
├── src/
│   ├── main.zig       # 主程序入口
│   └── allocator.zig  # 内存分配器实现
└── TUTORIAL.md        # 详细教程文档
```

## 🚀 快速开始

### 前置要求

- Zig 0.11.0 或更高版本
- 基本的 C/C++ 或系统编程知识

### 编译和运行

**推荐方式（适用于所有 Zig 版本）：**

```bash
# 直接运行
zig run src/main.zig

# 运行测试
zig test src/allocator.zig
```

**或者使用构建系统（Zig 0.11-0.14）：**

```bash
# 编译
zig build

# 运行
zig build run

# 运行测试
zig build test
```

**注意：** 如果使用 Zig 0.15+，构建 API 有变化，建议直接使用 `zig run` 和 `zig test` 命令。详见 [BUILD_NOTES.md](./BUILD_NOTES.md)。

## 📖 核心概念

### 1. 堆 vs 栈

**栈（Stack）**
- 自动管理，由编译器控制
- 速度快，但大小有限
- 函数局部变量存储在栈上
- LIFO（后进先出）结构

**堆（Heap）**
- 手动管理，需要分配和释放
- 大小灵活，但需要管理
- 动态分配的数据存储在堆上
- 需要分配器来管理

### 2. 内存对齐

CPU 访问对齐的内存地址更高效。例如，在 64 位系统上，`u64` 类型应该对齐到 8 字节边界。

### 3. 内存分配器的工作方式

1. **初始化**：从操作系统获取一大块内存
2. **分配**：根据请求大小，找到合适的空闲块
3. **释放**：标记内存块为空闲，可能合并相邻的空闲块
4. **管理**：跟踪哪些内存块在使用，哪些空闲

## 🎯 实现特性

- ✅ 简单的 First-Fit 分配算法
- ✅ 内存对齐支持
- ✅ 内存块合并（减少碎片）
- ✅ 基本的错误处理
- ✅ 调试信息输出

## 📝 教程章节

详细教程请查看 [TUTORIAL.md](./TUTORIAL.md)，包含：

1. Zig 内存管理基础
2. 堆栈详解
3. 内存对齐原理
4. 分配器设计思路
5. 代码逐行解析
6. 常见问题和优化方向

## 🔍 代码示例

```zig
const std = @import("std");
const MiniAllocator = @import("allocator.zig").MiniAllocator;

pub fn main() !void {
    // 创建一个 1KB 的内存池
    var buffer: [1024]u8 = undefined;
    var allocator = MiniAllocator.init(&buffer);
    
    // 分配内存
    const ptr = try allocator.alloc(64);
    defer allocator.free(ptr);
    
    // 使用内存...
}
```

## 🧪 测试

运行测试套件：

```bash
zig build test
```

## 📚 扩展学习

- [Zig 官方文档](https://ziglang.org/documentation/)
- [Zig 学习资源](https://github.com/ziglang/zig/wiki/Resources)
- 《操作系统概念》- 内存管理章节
- 《深入理解计算机系统》- 虚拟内存章节

## 🤝 贡献

欢迎提交问题和改进建议！

## 📄 许可证

MIT License

