import AppKit
@preconcurrency import Darwin
import Foundation

struct SystemSnapshot {
    let cpuUsage: Double
    let usedMemory: UInt64
    let freeMemory: UInt64
    let totalMemory: UInt64
    let uptime: TimeInterval
    let sampledAt: Date

    var memoryUsage: Double {
        guard totalMemory > 0 else { return 0 }
        return min(100, max(0, Double(usedMemory) / Double(totalMemory) * 100))
    }
}

final class SystemMetricsProvider {
    private var previousCPUTicks: [processor_cpu_load_info_data_t]?

    func sample() -> SystemSnapshot {
        let cpuUsage = sampleCPUUsage()
        let memory = sampleMemory()

        return SystemSnapshot(
            cpuUsage: cpuUsage,
            usedMemory: memory.used,
            freeMemory: memory.free,
            totalMemory: memory.total,
            uptime: ProcessInfo.processInfo.systemUptime,
            sampledAt: Date()
        )
    }

    private func sampleCPUUsage() -> Double {
        var cpuInfo: processor_info_array_t?
        var cpuInfoCount: mach_msg_type_number_t = 0
        var cpuCount: natural_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &cpuInfo,
            &cpuInfoCount
        )

        guard result == KERN_SUCCESS, let cpuInfo else {
            return previousCPUTicks == nil ? 0 : currentAverageCPUUsage()
        }

        let stride = Int(CPU_STATE_MAX)
        let tickCount = Int(cpuCount)
        let ticks = (0..<tickCount).map { index in
            let offset = index * stride
            return processor_cpu_load_info_data_t(
                cpu_ticks: (
                    UInt32(bitPattern: cpuInfo[offset + Int(CPU_STATE_USER)]),
                    UInt32(bitPattern: cpuInfo[offset + Int(CPU_STATE_SYSTEM)]),
                    UInt32(bitPattern: cpuInfo[offset + Int(CPU_STATE_IDLE)]),
                    UInt32(bitPattern: cpuInfo[offset + Int(CPU_STATE_NICE)])
                )
            )
        }

        vm_deallocate(
            mach_task_self_,
            vm_address_t(bitPattern: cpuInfo),
            vm_size_t(cpuInfoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
        )

        defer { previousCPUTicks = ticks }

        guard let previousCPUTicks, previousCPUTicks.count == ticks.count else {
            return 0
        }

        var totalDelta: UInt32 = 0
        var idleDelta: UInt32 = 0

        for (current, previous) in zip(ticks, previousCPUTicks) {
            let currentTicks = current.cpu_ticks
            let previousTicks = previous.cpu_ticks

            let user = currentTicks.0 - previousTicks.0
            let system = currentTicks.1 - previousTicks.1
            let idle = currentTicks.2 - previousTicks.2
            let nice = currentTicks.3 - previousTicks.3

            totalDelta += user + system + idle + nice
            idleDelta += idle
        }

        guard totalDelta > 0 else { return 0 }
        return min(100, max(0, (1 - Double(idleDelta) / Double(totalDelta)) * 100))
    }

    private func currentAverageCPUUsage() -> Double {
        let hostLoad = host_cpu_load_info()
        var load = hostLoad
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &load) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }

        guard result == KERN_SUCCESS else { return 0 }

        let user = Double(load.cpu_ticks.0)
        let system = Double(load.cpu_ticks.1)
        let idle = Double(load.cpu_ticks.2)
        let nice = Double(load.cpu_ticks.3)
        let total = user + system + idle + nice

        guard total > 0 else { return 0 }
        return min(100, max(0, (1 - idle / total) * 100))
    }

    private func sampleMemory() -> (used: UInt64, free: UInt64, total: UInt64) {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }

        var hostPageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &hostPageSize)
        let pageSize = UInt64(hostPageSize)
        let total = ProcessInfo.processInfo.physicalMemory

        guard result == KERN_SUCCESS else {
            return (used: 0, free: total, total: total)
        }

        let free = UInt64(stats.free_count + stats.inactive_count) * pageSize
        let compressed = UInt64(stats.compressor_page_count) * pageSize
        let active = UInt64(stats.active_count) * pageSize
        let wired = UInt64(stats.wire_count) * pageSize
        let used = min(total, active + wired + compressed)

        return (used: used, free: min(total, free), total: total)
    }
}

@MainActor
final class MenuInfoRowView: NSView {
    init(title: String, value: String?, image: NSImage?, progress: Double? = nil) {
        super.init(frame: NSRect(x: 0, y: 0, width: 260, height: progress == nil ? 30 : 44))

        let imageView = NSImageView(image: image ?? NSImage())
        imageView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
        imageView.contentTintColor = .secondaryLabelColor
        imageView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 13)
        titleLabel.textColor = .labelColor
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let valueLabel = NSTextField(labelWithString: value ?? "")
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        valueLabel.textColor = .labelColor
        valueLabel.alignment = .right
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(imageView)
        addSubview(titleLabel)
        addSubview(valueLabel)

        var constraints = [
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            imageView.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            imageView.widthAnchor.constraint(equalToConstant: 16),
            imageView.heightAnchor.constraint(equalToConstant: 16),

            titleLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
            titleLabel.centerYAnchor.constraint(equalTo: imageView.centerYAnchor),

            valueLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 12),
            valueLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            valueLabel.centerYAnchor.constraint(equalTo: imageView.centerYAnchor)
        ]

        if let progress {
            let progressView = NSProgressIndicator()
            progressView.style = .bar
            progressView.controlSize = .small
            progressView.isIndeterminate = false
            progressView.minValue = 0
            progressView.maxValue = 100
            progressView.doubleValue = min(100, max(0, progress))
            progressView.translatesAutoresizingMaskIntoConstraints = false
            addSubview(progressView)

            constraints.append(contentsOf: [
                progressView.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
                progressView.trailingAnchor.constraint(equalTo: valueLabel.trailingAnchor),
                progressView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 5),
                progressView.heightAnchor.constraint(equalToConstant: 4)
            ])
        }

        NSLayoutConstraint.activate(constraints)
    }

    required init?(coder: NSCoder) {
        nil
    }
}

@MainActor
final class MenuSectionHeaderView: NSView {
    init(title: String, image: NSImage?) {
        super.init(frame: NSRect(x: 0, y: 0, width: 260, height: 28))

        let imageView = NSImageView(image: image ?? NSImage())
        imageView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        imageView.contentTintColor = .labelColor
        imageView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(imageView)
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 16),
            imageView.heightAnchor.constraint(equalToConstant: 16),

            titleLabel.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 10),
            titleLabel.centerYAnchor.constraint(equalTo: imageView.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14)
        ])
    }

    required init?(coder: NSCoder) {
        nil
    }
}

enum LaunchAgentError: LocalizedError {
    case executableNotFound

    var errorDescription: String? {
        switch self {
        case .executableNotFound:
            return "Unable to determine an executable path for launch at login."
        }
    }
}

final class LaunchAgentManager {
    private let fileManager = FileManager.default
    private let label = "com.catalyst1998.StatusBarMonitor"

    var isEnabled: Bool {
        fileManager.fileExists(atPath: launchAgentURL.path)
    }

    @discardableResult
    func ensureEnabled() -> Error? {
        guard !isEnabled else { return nil }

        do {
            try setEnabled(true)
            return nil
        } catch {
            return error
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try installLaunchAgent()
        } else {
            try removeLaunchAgent()
        }
    }

    private var launchAgentURL: URL {
        fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(label).plist", isDirectory: false)
    }

    private func installLaunchAgent() throws {
        try fileManager.createDirectory(
            at: launchAgentURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let plist = try launchAgentPlist()
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: launchAgentURL, options: .atomic)
    }

    private func removeLaunchAgent() throws {
        guard fileManager.fileExists(atPath: launchAgentURL.path) else { return }
        try fileManager.removeItem(at: launchAgentURL)
    }

    private func launchAgentPlist() throws -> [String: Any] {
        let executablePath = try currentExecutablePath()

        return [
            "Label": label,
            "ProgramArguments": [executablePath],
            "RunAtLoad": true,
            "KeepAlive": false,
            "LimitLoadToSessionType": ["Aqua"],
            "WorkingDirectory": URL(fileURLWithPath: executablePath).deletingLastPathComponent().path
        ]
    }

    private func currentExecutablePath() throws -> String {
        if let executableURL = Bundle.main.executableURL?.resolvingSymlinksInPath(),
           fileManager.isExecutableFile(atPath: executableURL.path) {
            return executableURL.path
        }

        let fallbackPath = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath().path
        guard fileManager.isExecutableFile(atPath: fallbackPath) else {
            throw LaunchAgentError.executableNotFound
        }

        return fallbackPath
    }
}

@MainActor
final class StatusBarApp: NSObject, NSApplicationDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let metricsProvider = SystemMetricsProvider()
    private let launchAgentManager = LaunchAgentManager()
    private let byteFormatter = ByteCountFormatter()
    private let timeFormatter = DateFormatter()
    private var timer: Timer?
    private var latestSnapshot: SystemSnapshot?
    private var launchAgentErrorDescription: String?

    override init() {
        byteFormatter.countStyle = .memory
        byteFormatter.allowedUnits = [.useGB, .useMB]

        timeFormatter.timeStyle = .medium
        timeFormatter.dateStyle = .none

        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        if let error = launchAgentManager.ensureEnabled() {
            launchAgentErrorDescription = error.localizedDescription
            fputs("Failed to enable launch at login: \(error.localizedDescription)\n", stderr)
        }

        if let button = statusItem.button {
            button.image = symbol("waveform.path.ecg")
            button.image?.isTemplate = true
            button.imagePosition = .imageLeading
            button.title = " --% | --%"
            button.toolTip = "System Monitor"
        }

        rebuildMenu()
        refreshMetrics()

        timer = Timer.scheduledTimer(
            timeInterval: 2,
            target: self,
            selector: #selector(refreshMetrics),
            userInfo: nil,
            repeats: true
        )
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
    }

    @objc private func refreshMetrics() {
        latestSnapshot = metricsProvider.sample()
        updateStatusTitle()
        rebuildMenu()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func updateStatusTitle() {
        guard let latestSnapshot, let button = statusItem.button else { return }
        button.title = " \(percent(latestSnapshot.cpuUsage)) | \(percent(latestSnapshot.memoryUsage))"
        button.toolTip = "CPU \(percent(latestSnapshot.cpuUsage)) | Memory \(percent(latestSnapshot.memoryUsage))"
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false

        if let snapshot = latestSnapshot {
            menu.addItem(sectionItem("CPU", symbolName: "cpu"))
            menu.addItem(infoItem("Usage", value: percent(snapshot.cpuUsage), symbolName: "speedometer", progress: snapshot.cpuUsage))

            menu.addItem(.separator())
            menu.addItem(sectionItem("Memory", symbolName: "memorychip"))
            menu.addItem(infoItem("Usage", value: percent(snapshot.memoryUsage), symbolName: "chart.pie", progress: snapshot.memoryUsage))
            menu.addItem(infoItem("Used", value: byteFormatter.string(fromByteCount: Int64(snapshot.usedMemory)), symbolName: "internaldrive"))
            menu.addItem(infoItem("Free", value: byteFormatter.string(fromByteCount: Int64(snapshot.freeMemory)), symbolName: "tray"))

            menu.addItem(.separator())
            menu.addItem(sectionItem("System", symbolName: "desktopcomputer"))
            menu.addItem(infoItem("Uptime", value: formatDuration(snapshot.uptime), symbolName: "clock"))
            menu.addItem(infoItem("Updated", value: timeFormatter.string(from: snapshot.sampledAt), symbolName: "arrow.triangle.2.circlepath"))
        } else {
            menu.addItem(infoItem("Collecting metrics", value: nil, symbolName: "hourglass"))
        }

        menu.addItem(.separator())
        menu.addItem(actionItem(
            "Launch at Login",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: "",
            symbolName: launchAgentManager.isEnabled ? "checkmark.circle" : "circle"
        ))
        menu.items.last?.state = launchAgentManager.isEnabled ? .on : .off

        if let launchAgentErrorDescription {
            menu.addItem(infoItem("Auto Start", value: launchAgentErrorDescription, symbolName: "exclamationmark.triangle"))
        }

        menu.addItem(.separator())
        menu.addItem(actionItem("Refresh Now", action: #selector(refreshMetrics), keyEquivalent: "r", symbolName: "arrow.clockwise"))
        menu.addItem(actionItem("Quit", action: #selector(quit), keyEquivalent: "q", symbolName: "power"))

        statusItem.menu = menu
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            try launchAgentManager.setEnabled(!launchAgentManager.isEnabled)
            launchAgentErrorDescription = nil
        } catch {
            launchAgentErrorDescription = error.localizedDescription
            NSSound.beep()
        }

        rebuildMenu()
    }

    private func sectionItem(_ title: String, symbolName: String) -> NSMenuItem {
        let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        item.view = MenuSectionHeaderView(title: title, image: symbol(symbolName))
        item.isEnabled = false
        return item
    }

    private func infoItem(_ title: String, value: String?, symbolName: String, progress: Double? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        item.view = MenuInfoRowView(title: title, value: value, image: symbol(symbolName), progress: progress)
        item.isEnabled = false
        return item
    }

    private func actionItem(_ title: String, action: Selector, keyEquivalent: String, symbolName: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.image = symbol(symbolName)
        return item
    }

    private func symbol(_ name: String) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration)
    }

    private func percent(_ value: Double) -> String {
        "\(Int(value.rounded()))%"
    }

    private func formatDuration(_ interval: TimeInterval) -> String {
        let seconds = Int(interval)
        let days = seconds / 86_400
        let hours = (seconds % 86_400) / 3_600
        let minutes = (seconds % 3_600) / 60

        if days > 0 {
            return "\(days)d \(hours)h \(minutes)m"
        }

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }

        return "\(minutes)m"
    }
}

let app = NSApplication.shared
let delegate = StatusBarApp()
app.delegate = delegate
app.run()
