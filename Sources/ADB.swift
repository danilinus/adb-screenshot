import Foundation

struct ShotError: Error, Equatable {
    let title: String
    let detail: String
    /// Поможет ли подключение по IP: тогда в уведомлении появится кнопка.
    var offersConnect = false
}

struct Device: Equatable {
    let serial: String
    /// Постоянный идентификатор: у телефона не зависит от способа подключения.
    let id: String
    let name: String
    let isEmulator: Bool

    var isWireless: Bool { !isEmulator && (serial.contains(":") || serial.contains("._adb-tls")) }
    var connection: String { isEmulator ? L("emulator") : isWireless ? "Wi‑Fi" : "USB" }
}

struct ADB {
    let path: String

    static func locate(environment: [String: String] = ProcessInfo.processInfo.environment) throws -> ADB {
        var candidates = ["ANDROID_HOME", "ANDROID_SDK_ROOT"].compactMap { environment[$0] }.map { $0 + "/platform-tools/adb" }
        candidates += [NSHomeDirectory() + "/Library/Android/sdk/platform-tools/adb",
                       "/opt/homebrew/bin/adb", "/usr/local/bin/adb", "/opt/local/bin/adb"]
        guard let found = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            throw ShotError(title: L("adb not found"), detail: L("Install Android SDK Platform-Tools"))
        }
        return ADB(path: found)
    }

    func run(_ args: [String], timeout: TimeInterval) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do { try process.run() } catch {
            throw ShotError(title: L("Could not run adb"), detail: error.localizedDescription)
        }
        var timedOut = false
        let killer = DispatchWorkItem { timedOut = true; process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        killer.cancel()
        if timedOut { throw ShotError(title: L("Device is not responding"), detail: L("Check the cable or Wi‑Fi"), offersConnect: true) }
        return data
    }

    func devices(includeEmulators: Bool, lastUsedID: String?) throws -> [Device] {
        let list = String(decoding: try run(["devices"], timeout: 12), as: UTF8.self)
        let rows = list.split(whereSeparator: \.isNewline).compactMap { line -> (serial: String, state: String)? in
            let parts = line.split(separator: "\t").map(String.init)
            return parts.count == 2 ? (parts[0], parts[1]) : nil
        }

        let ready = rows.filter { $0.state == "device" }
        var described = [Device?](repeating: nil, count: ready.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: ready.count) { i in
            let device = describe(ready[i].serial)
            lock.lock(); described[i] = device; lock.unlock()
        }
        let all = described.compactMap { $0 }
        let result = Self.arrange(all.filter { includeEmulators || !$0.isEmulator }, lastUsedID: lastUsedID)

        if result.isEmpty {
            let phones = rows.filter { !$0.serial.hasPrefix("emulator-") }
            if phones.contains(where: { $0.state == "unauthorized" }) {
                throw ShotError(title: L("Device access denied"), detail: L("Allow debugging on the phone screen"))
            }
            if phones.contains(where: { $0.state == "offline" }) {
                throw ShotError(title: L("Device is offline"), detail: L("Reconnect the phone"), offersConnect: true)
            }
            throw ShotError(title: L("No device connected"),
                            detail: all.isEmpty ? L("Connect a phone with USB debugging enabled") : L("Emulators are turned off in Settings"),
                            offersConnect: true)
        }
        return result
    }

    /// Приводит введённое к виду «адрес:порт». Порт по умолчанию — 5555, как у самого adb,
    /// в том числе если после двоеточия ничего не ввели.
    static func address(from input: String) -> String? {
        // На русской цифровой клавиатуре вместо точки вводится запятая.
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        let pattern = #/([A-Za-z0-9][A-Za-z0-9._\-]*|\[[0-9A-Fa-f:.]+\])(?::([0-9]{1,5})?)?/#
        guard !text.contains(".."), let match = text.wholeMatch(of: pattern), match.1.last != "." else { return nil }
        let port = match.2.flatMap { $0 }.flatMap { Int($0) } ?? 5555
        return (1...65535).contains(port) ? "\(match.1):\(port)" : nil
    }

    /// Подключает телефон по сети. adb сообщает об ошибке текстом, код возврата у него и тогда нулевой.
    func connect(to address: String) throws -> Device {
        let reply = String(decoding: try run(["connect", address], timeout: 12), as: UTF8.self)
        let denied = ShotError(title: L("Device access denied"), detail: L("Allow debugging on the phone screen"), offersConnect: true)
        if reply.contains("failed to authenticate") { throw denied }
        guard reply.contains("connected to \(address)"), !reply.contains("failed to connect") else {
            throw ShotError(title: L("Could not connect to %@", address), detail: L("Check the address and debugging over Wi‑Fi"), offersConnect: true)
        }
        // Сразу после подключения устройство ещё секунду-другую может числиться офлайн.
        for attempt in 0..<6 {
            if attempt > 0 { Thread.sleep(forTimeInterval: 0.5) }
            if let device = describe(address) { return device }
        }
        let list = String(decoding: try run(["devices"], timeout: 12), as: UTF8.self)
        if list.contains("\(address)\tunauthorized") { throw denied }
        throw ShotError(title: L("Device is offline"), detail: L("Reconnect the phone"), offersConnect: true)
    }

    private func describe(_ serial: String) -> Device? {
        let keys = ["ro.kernel.qemu", "ro.boot.qemu", "ro.boot.qemu.avd_name", "ro.kernel.qemu.avd_name",
                    "ro.serialno", "ro.vendor.oplus.market.name", "ro.product.manufacturer", "ro.product.model"]
        let query = keys.map { "getprop \($0)" }.joined(separator: "; ")
        guard let data = try? run(["-s", serial, "shell", query], timeout: 8) else { return nil }
        let p = String(decoding: data, as: UTF8.self)
            .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard p.count >= keys.count else { return nil }

        let model = p[7].lowercased().hasPrefix(p[6].lowercased()) ? p[7] : "\(p[6]) \(p[7])"
        // Эмулятор, подключённый через `adb connect`, по серийнику не отличить, поэтому смотрим и на qemu.
        if serial.hasPrefix("emulator-") || p[0] == "1" || p[1] == "1" {
            let avd = p[2].isEmpty ? p[3] : p[2]
            return Device(serial: serial, id: "emulator:" + (avd.isEmpty ? serial : avd),
                          name: avd.isEmpty ? model : avd.replacingOccurrences(of: "_", with: " "), isEmulator: true)
        }
        return Device(serial: serial, id: p[4].isEmpty ? serial : p[4], name: p[5].isEmpty ? model : p[5], isEmulator: false)
    }

    /// Порядок: последнее использованное, затем телефоны (USB раньше Wi‑Fi), затем эмуляторы.
    /// Телефон, видимый и по USB, и по Wi‑Fi, остаётся один раз, по USB.
    static func arrange(_ devices: [Device], lastUsedID: String?) -> [Device] {
        func rank(_ d: Device) -> Int { d.isEmulator ? 2 : d.isWireless ? 1 : 0 }
        var unique: [Device] = []
        for d in devices.enumerated().sorted(by: { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }).map(\.element)
        where !unique.contains(where: { $0.id == d.id }) { unique.append(d) }
        if let i = unique.firstIndex(where: { $0.id == lastUsedID }) { unique.insert(unique.remove(at: i), at: 0) }
        return unique
    }

    func screenshot(_ device: Device) throws -> Data {
        let data = try run(["-s", device.serial, "exec-out", "screencap -p 2>/dev/null"], timeout: 20)
        // Некоторые прошивки печатают предупреждение перед PNG, поэтому ищем сигнатуру.
        let signature = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        guard let start = data.range(of: signature)?.lowerBound else {
            throw ShotError(title: L("Could not take a screenshot"), detail: device.name)
        }
        return data.subdata(in: start..<data.endIndex)
    }
}

enum ShotFile {
    static func save(_ png: Data, deviceName: String, in folder: URL, date: Date = Date()) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH-mm-ss"
        let safeName = deviceName.components(separatedBy: CharacterSet(charactersIn: "/:\\")).joined(separator: "-")
        let base = "\(safeName) \(f.string(from: date))"
        var url = folder.appendingPathComponent(base + ".png")
        var n = 2
        while fm.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(base) (\(n)).png")
            n += 1
        }
        try png.write(to: url, options: .withoutOverwriting)
        return url
    }
}
