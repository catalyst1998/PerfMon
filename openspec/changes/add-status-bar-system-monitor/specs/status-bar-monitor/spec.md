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

### Requirement: 登录时自动启动
应用 SHALL 支持在用户登录 macOS 时自动启动，并在菜单中提供该行为的可见控制。

#### Scenario: 首次启动应用
- **WHEN** 用户首次启动应用且当前用户尚未配置该应用的登录启动项
- **THEN** 应用为当前用户写入 LaunchAgent 配置
- **AND** 后续用户登录 macOS 时会自动启动该应用。

#### Scenario: 用户查看菜单中的启动状态
- **WHEN** 用户打开状态栏菜单
- **THEN** 菜单展示一个用于控制登录时启动的操作项
- **AND** 该操作项反映当前配置状态。

#### Scenario: 用户关闭登录时启动
- **WHEN** 用户在菜单中关闭登录时启动
- **THEN** 应用移除当前用户对应的 LaunchAgent 配置
- **AND** 后续登录时不再自动启动。
