## Overview

该监控器是一个原生 Swift/AppKit 菜单栏应用。Swift Package Manager 会构建一个小型常驻进程，该进程创建 `NSStatusItem`，通过 Darwin API 采样系统指标，并按定时器刷新状态栏标题和菜单内容。

## Architecture

- `StatusBarApp`: 应用 delegate，负责生命周期、菜单构建、定时器管理和 UI 更新。
- `SystemMetricsProvider`: 读取 CPU 计数器、VM 统计、物理内存和系统运行时间。
- `SystemSnapshot`: 从采样层传递到 UI 层的不可变快照值。
- `LaunchAgentManager`: 负责为当前用户创建和删除 `~/Library/LaunchAgents` 下的 LaunchAgent plist，以控制登录时自动启动。

## Sampling

CPU 使用率通过 `host_processor_info` 获取连续两次采样之间的 CPU tick 差值计算。内存使用率通过 `host_statistics64` 和 `ProcessInfo.processInfo.physicalMemory` 读取 VM 页统计和物理内存，并计算已用/空闲内存。

## Packaging

SwiftPM 让项目易于检查和构建：

```bash
swift build
swift run StatusBarMonitor
```

可执行文件本身就是菜单栏应用进程。后续如果需要开机启动、签名和分发，可以基于 `swift build -c release` 的产物或 Xcode 工程封装为 `.app` bundle。

## Launch at Login

应用在启动时会检查当前用户是否已存在对应的 LaunchAgent 配置；如果不存在，则自动写入一个基于当前可执行文件路径的 plist。状态栏菜单同时提供一个显式开关，让用户可以启用或关闭该行为。

LaunchAgent 配置位于：

```text
~/Library/LaunchAgents/com.catalyst1998.StatusBarMonitor.plist
```

plist 使用 `ProgramArguments` 指向当前可执行文件，并设置 `RunAtLoad = true` 与 `LimitLoadToSessionType = Aqua`，确保用户登录图形会话后自动拉起应用。

## Tradeoffs

- CPU 使用率在第二次采样前会显示为 `0%`，因为基于差值的 CPU 计算需要上一帧读数。
- 第一版聚焦 CPU 和内存，网络、磁盘、GPU 和温度传感器留作后续能力。
- 直接使用 AppKit，避免引入更重的 UI 技术栈。
- 登录启动依赖当前可执行文件路径；如果用户更换了构建产物位置，需要重新启动一次应用以刷新 LaunchAgent 配置。
