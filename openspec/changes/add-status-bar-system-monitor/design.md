## Overview

该监控器是一个原生 Swift/AppKit 菜单栏应用。Swift Package Manager 会构建一个小型常驻进程，该进程创建 `NSStatusItem`，通过 Darwin API 采样系统指标，并按定时器刷新状态栏标题和菜单内容。

## Architecture

- `StatusBarApp`: 应用 delegate，负责生命周期、菜单构建、定时器管理和 UI 更新。
- `SystemMetricsProvider`: 读取 CPU 计数器、VM 统计、物理内存和系统运行时间。
- `SystemSnapshot`: 从采样层传递到 UI 层的不可变快照值。

## Sampling

CPU 使用率通过 `host_processor_info` 获取连续两次采样之间的 CPU tick 差值计算。内存使用率通过 `host_statistics64` 和 `ProcessInfo.processInfo.physicalMemory` 读取 VM 页统计和物理内存，并计算已用/空闲内存。

## Packaging

SwiftPM 让项目易于检查和构建：

```bash
swift build
swift run StatusBarMonitor
```

可执行文件本身就是菜单栏应用进程。后续如果需要开机启动、签名和分发，可以基于 `swift build -c release` 的产物或 Xcode 工程封装为 `.app` bundle。

## Tradeoffs

- CPU 使用率在第二次采样前会显示为 `0%`，因为基于差值的 CPU 计算需要上一帧读数。
- 第一版聚焦 CPU 和内存，网络、磁盘、GPU 和温度传感器留作后续能力。
- 直接使用 AppKit，避免引入更重的 UI 技术栈。
