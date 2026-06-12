## ADDED Requirements

### Requirement: 菜单栏系统摘要
应用 SHALL 作为 macOS 菜单栏工具运行，并在系统状态栏中展示紧凑的 CPU 和内存实时摘要。

#### Scenario: 实时刷新标题
- **WHEN** 应用正在运行
- **THEN** 状态栏标题会按固定间隔自动更新
- **AND** 标题包含 CPU 百分比和内存百分比。

### Requirement: 系统详情菜单
应用 SHALL 提供状态栏菜单，展示当前 CPU、内存、系统运行时间，并提供手动刷新和退出控制。

#### Scenario: 用户打开菜单
- **WHEN** 用户点击状态栏项
- **THEN** 菜单展示详细的 CPU 使用率、内存使用率、空闲内存、已用内存、系统运行时间和最后更新时间。

#### Scenario: 用户手动刷新
- **WHEN** 用户选择刷新操作
- **THEN** 应用立即采样系统指标
- **AND** 状态栏标题和菜单数值会被更新。

### Requirement: 原生 macOS 形态
应用 SHALL 使用原生 macOS API，并且 SHALL NOT 依赖浏览器运行时或第三方监控服务。

#### Scenario: 应用启动
- **WHEN** 用户在 macOS 上启动可执行文件
- **THEN** 应用出现在菜单栏中
- **AND** 不显示 Dock 图标。
