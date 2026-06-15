## Why

macOS 用户需要一个轻量方式查看 CPU 和内存压力，而不必打开“活动监视器”。本项目应提供一个原生状态栏工具：不显示在 Dock 中，自动刷新，并提供足够的系统信息用于快速判断当前机器状态。

## What Changes

- 新增一个原生 macOS 菜单栏应用。
- 在状态栏标题中实时显示 CPU 和内存使用率。
- 在下拉菜单中展示 CPU、内存、系统运行时间、手动刷新和退出操作。
- 在首次启动时为当前用户注册登录时自动启动能力，并允许在菜单中切换。
- 使用 OpenSpec 工件在实现前和实现过程中描述预期行为。

## Capabilities

### New Capabilities
- `status-bar-monitor`: 用于监控 CPU 和内存的原生 macOS 菜单栏能力。

### Modified Capabilities

无。

## Impact

- 新增一个 Swift Package Manager 可执行目标。
- 使用 macOS 可用的 AppKit 和 Mach host statistics API。
- 不需要第三方运行时依赖。
