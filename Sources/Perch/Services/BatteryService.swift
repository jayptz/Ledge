import Combine
import Foundation
import IOKit.ps

struct MacBattery: Equatable, Sendable {
    var percent: Int
    var isCharging: Bool
    var isPluggedIn: Bool
    var isCharged: Bool
    var minutesToEmpty: Int?
    var minutesToFull: Int?

    var symbolName: String {
        let tier: String
        switch percent {
        case ..<13: tier = "0"
        case ..<38: tier = "25"
        case ..<63: tier = "50"
        case ..<88: tier = "75"
        default: tier = "100"
        }
        if isCharging {
            // `battery.0.bolt` is missing on some systems; step up one tier.
            let boltTier = tier == "0" ? "25" : tier
            return "battery.\(boltTier).bolt"
        }
        return "battery.\(tier)"
    }

    var statusText: String {
        if isCharging {
            if let minutesToFull, minutesToFull > 0 {
                return "Charging · \(Self.format(minutes: minutesToFull))"
            }
            return "Charging"
        }
        if isPluggedIn {
            return (isCharged || percent >= 100) ? "Charged" : "Plugged In"
        }
        if let minutesToEmpty, minutesToEmpty > 0 {
            return "\(Self.format(minutes: minutesToEmpty)) left"
        }
        return "On Battery"
    }

    private static func format(minutes: Int) -> String {
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        let remain = minutes % 60
        if remain == 0 { return "\(hours)h" }
        return "\(hours)h \(remain)m"
    }
}

struct AirPodsBattery: Equatable, Sendable {
    var name: String
    var left: Int?
    var right: Int?
    var caseLevel: Int?
    var single: Int?

    var hasAnyLevel: Bool {
        left != nil || right != nil || caseLevel != nil || single != nil
    }

    var symbolName: String {
        let lower = name.lowercased()
        if lower.contains("max") { return "airpodsmax" }
        if lower.contains("pro") { return "airpodspro" }
        return "airpods"
    }

    var accessibilityLabel: String {
        var parts = [name]
        if let left { parts.append("left \(left) percent") }
        if let right { parts.append("right \(right) percent") }
        if let caseLevel { parts.append("case \(caseLevel) percent") }
        if left == nil, right == nil, let single { parts.append("\(single) percent") }
        return parts.joined(separator: ", ")
    }
}

final class BatteryService: ObservableObject {
    @Published private(set) var mac: MacBattery?
    @Published private(set) var airPods: AirPodsBattery?

    private var isMonitoring = false
    private var generation = 0
    private var macTimer: Timer?
    private var airPodsTask: Task<Void, Never>?
    private var powerSource: CFRunLoopSource?
    private var powerContext: UnsafeMutableRawPointer?
    private let powerBox = PowerCallbackBox()

    /// Mac charge is cheap (IOKit). AirPods spawn `system_profiler`, so that loop is slower.
    func setMonitoring(_ monitoring: Bool) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard monitoring != isMonitoring else { return }
        isMonitoring = monitoring
        generation += 1

        if monitoring {
            refreshMacBattery()
            startMacUpdates()
            let generation = self.generation
            airPodsTask = Task { [weak self] in
                await self?.runAirPodsUpdates(generation: generation)
            }
        } else {
            stopMacUpdates()
            airPodsTask?.cancel()
            airPodsTask = nil
        }
    }

    private func startMacUpdates() {
        let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            self?.refreshMacBattery()
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        macTimer = timer
        startPowerNotifications()
    }

    private func stopMacUpdates() {
        macTimer?.invalidate()
        macTimer = nil
        stopPowerNotifications()
    }

    private func refreshMacBattery() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard isMonitoring else { return }
        let next = MacBatteryReader.read()
        if next != mac {
            mac = next
        }
    }

    private func runAirPodsUpdates(generation: Int) async {
        while !Task.isCancelled {
            let read = await Task.detached(priority: .utility) {
                AirPodsProbe.read()
            }.value
            let keepGoing = await MainActor.run { () -> Bool in
                guard generation == self.generation, self.isMonitoring else { return false }
                if read.succeeded, self.airPods != read.airPods {
                    self.airPods = read.airPods
                }
                return true
            }
            guard keepGoing, !Task.isCancelled else { return }
            do {
                try await Task.sleep(for: .seconds(60))
            } catch {
                return
            }
        }
    }

    private func startPowerNotifications() {
        guard powerSource == nil else { return }
        powerBox.service = self
        let context = Unmanaged.passRetained(powerBox).toOpaque()
        powerContext = context
        guard let created = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let box = Unmanaged<PowerCallbackBox>.fromOpaque(context).takeUnretainedValue()
            DispatchQueue.main.async {
                box.service?.refreshMacBattery()
            }
        }, context) else {
            Unmanaged<PowerCallbackBox>.fromOpaque(context).release()
            powerContext = nil
            return
        }
        let source = created.takeRetainedValue()
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        powerSource = source
    }

    private func stopPowerNotifications() {
        if let powerSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), powerSource, .commonModes)
            self.powerSource = nil
        }
        if let powerContext {
            Unmanaged<PowerCallbackBox>.fromOpaque(powerContext).release()
            self.powerContext = nil
        }
    }
}

/// Retained for the life of the IOKit run-loop source. The source only holds a raw pointer.
private final class PowerCallbackBox {
    weak var service: BatteryService?
}

private enum MacBatteryReader {
    static func read() -> MacBattery? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return nil }
        guard let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() else { return nil }

        for case let source as NSObject in sources as NSArray {
            guard let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as NSDictionary? else {
                continue
            }
            guard string(info[kIOPSTypeKey]) == kIOPSInternalBatteryType else { continue }
            if bool(info[kIOPSIsPresentKey]) == false { continue }
            guard let current = integer(info[kIOPSCurrentCapacityKey]),
                  let maxCapacity = integer(info[kIOPSMaxCapacityKey]),
                  maxCapacity > 0 else { continue }

            let percent = min(100, max(0, Int((Double(current) / Double(maxCapacity) * 100).rounded())))
            let charging = bool(info[kIOPSIsChargingKey]) ?? false
            let state = string(info[kIOPSPowerSourceStateKey])
            return MacBattery(
                percent: percent,
                isCharging: charging,
                isPluggedIn: state == kIOPSACPowerValue || charging,
                isCharged: bool(info[kIOPSIsChargedKey]) ?? false,
                minutesToEmpty: minutes(info[kIOPSTimeToEmptyKey]),
                minutesToFull: minutes(info[kIOPSTimeToFullChargeKey])
            )
        }
        return nil
    }

    private static func minutes(_ value: Any?) -> Int? {
        guard let value = integer(value), value > 0, value < 24 * 60 else { return nil }
        return value
    }

    private static func integer(_ value: Any?) -> Int? {
        switch value {
        case let int as Int:
            return int
        case let number as NSNumber:
            return number.intValue
        default:
            return nil
        }
    }

    private static func bool(_ value: Any?) -> Bool? {
        switch value {
        case let flag as Bool:
            return flag
        case let number as NSNumber:
            return number.boolValue
        default:
            return nil
        }
    }

    private static func string(_ value: Any?) -> String? {
        switch value {
        case let text as String:
            return text
        case let number as NSNumber:
            return number.stringValue
        default:
            return nil
        }
    }
}

private struct AirPodsProbeResult: Sendable {
    var succeeded: Bool
    var airPods: AirPodsBattery?
}

private enum AirPodsProbe {
    static func read() -> AirPodsProbeResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["SPBluetoothDataType", "-json"]
        process.qualityOfService = .utility
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return AirPodsProbeResult(succeeded: false, airPods: nil)
        }

        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 20) {
            if process.isRunning {
                process.terminate()
            }
        }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            return AirPodsProbeResult(succeeded: false, airPods: nil)
        }
        return parse(data)
    }

    /// `device_connected` entries are either `{ "Name": { ... } }` or flat dictionaries with `device_name`.
    static func parse(_ data: Data) -> AirPodsProbeResult {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return AirPodsProbeResult(succeeded: false, airPods: nil)
        }
        let devices = connectedDevices(in: root)
        for device in devices where isAirPods(name: device.name, info: device.info) {
            let battery = AirPodsBattery(
                name: device.name,
                left: percent(from: device.info["device_batteryLevelLeft"]),
                right: percent(from: device.info["device_batteryLevelRight"]),
                caseLevel: percent(from: device.info["device_batteryLevelCase"]),
                single: percent(from: device.info["device_batteryLevel"])
                    ?? percent(from: device.info["device_batteryLevelMain"])
            )
            if battery.hasAnyLevel {
                return AirPodsProbeResult(succeeded: true, airPods: battery)
            }
        }
        return AirPodsProbeResult(succeeded: true, airPods: nil)
    }

    private struct RawDevice {
        var name: String
        var info: [String: Any]
    }

    private static func connectedDevices(in root: [String: Any]) -> [RawDevice] {
        guard let sections = root["SPBluetoothDataType"] as? [Any] else { return [] }
        var found: [RawDevice] = []
        for case let section as [String: Any] in sections {
            if let connected = section["device_connected"] {
                found.append(contentsOf: devices(in: connected, requireConnectedFlag: false))
            }
            if let titled = section["device_title"] {
                found.append(contentsOf: devices(in: titled, requireConnectedFlag: true))
            }
        }
        return found
    }

    private static func devices(in value: Any, requireConnectedFlag: Bool) -> [RawDevice] {
        let items: [Any]
        if let array = value as? [Any] {
            items = array
        } else if let dictionary = value as? [String: Any] {
            items = [dictionary]
        } else {
            return []
        }

        var result: [RawDevice] = []
        for case let dict as [String: Any] in items {
            let nested: [RawDevice] = dict.compactMap { key, raw in
                guard !key.hasPrefix("device_"), let info = raw as? [String: Any] else { return nil }
                return RawDevice(name: key, info: info)
            }
            if !nested.isEmpty {
                for device in nested where !requireConnectedFlag || isConnected(device.info) {
                    result.append(device)
                }
            } else if let name = dict["device_name"] as? String {
                if !requireConnectedFlag || isConnected(dict) {
                    result.append(RawDevice(name: name, info: dict))
                }
            }
        }
        return result
    }

    private static func isConnected(_ info: [String: Any]) -> Bool {
        let flag = info["device_isconnected"] ?? info["device_connected"]
        switch flag {
        case let value as Bool:
            return value
        case let value as String:
            let lower = value.lowercased()
            return lower.contains("yes") || lower == "true"
        case let number as NSNumber:
            return number.boolValue
        default:
            return false
        }
    }

    private static func isAirPods(name: String, info: [String: Any]) -> Bool {
        if name.range(of: "airpod", options: .caseInsensitive) != nil { return true }
        if name.range(of: "beats", options: .caseInsensitive) != nil { return false }
        let vendor = (info["device_vendorID"] as? String)?.lowercased() ?? ""
        let minor = ((info["device_minorType"] as? String) ?? (info["device_minorClassOfDevice"] as? String) ?? "")
            .lowercased()
        let apple = vendor.contains("004c") || vendor == "apple"
        let headphones = minor.contains("head")
        let splitBattery = info["device_batteryLevelLeft"] != nil || info["device_batteryLevelRight"] != nil
        return apple && headphones && splitBattery
    }

    private static func percent(from value: Any?) -> Int? {
        switch value {
        case let int as Int:
            return clamp(Double(int), fractional: false)
        case let double as Double:
            return clamp(double, fractional: double > 0 && double < 1)
        case let number as NSNumber:
            let double = number.doubleValue
            let fractional = double > 0 && double < 1 && number.stringValue.contains(".")
            return clamp(double, fractional: fractional)
        case let string as String:
            let cleaned = string
                .replacingOccurrences(of: "%", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let double = Double(cleaned) else { return nil }
            let fractional = cleaned.contains(".") && double > 0 && double <= 1
            return clamp(double, fractional: fractional)
        default:
            return nil
        }
    }

    private static func clamp(_ value: Double, fractional: Bool) -> Int? {
        guard value.isFinite else { return nil }
        let scaled = fractional ? value * 100 : value
        guard scaled >= 0, scaled <= 100 else { return nil }
        return Int(scaled.rounded())
    }
}
