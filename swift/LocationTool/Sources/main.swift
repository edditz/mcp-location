import Foundation
import CoreLocation

// 位置结果结构
struct LocationResult: Codable {
    let latitude: Double?
    let longitude: Double?
    let accuracy: Double?
    let timestamp: String?
    let error: String?
    let message: String?

    static func success(latitude: Double, longitude: Double, accuracy: Double) -> LocationResult {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return LocationResult(
            latitude: latitude,
            longitude: longitude,
            accuracy: accuracy,
            timestamp: formatter.string(from: Date()),
            error: nil,
            message: nil
        )
    }

    static func denied() -> LocationResult {
        return LocationResult(
            latitude: nil,
            longitude: nil,
            accuracy: nil,
            timestamp: nil,
            error: "location_access_denied",
            message: "位置权限被拒绝。请在 系统设置 → 隐私与安全 → 定位服务 中开启权限"
        )
    }

    static func timeout() -> LocationResult {
        return LocationResult(
            latitude: nil,
            longitude: nil,
            accuracy: nil,
            timestamp: nil,
            error: "timeout",
            message: "定位请求超时"
        )
    }

    static func unavailable(_ message: String) -> LocationResult {
        return LocationResult(
            latitude: nil,
            longitude: nil,
            accuracy: nil,
            timestamp: nil,
            error: "unavailable",
            message: message
        )
    }
}

// 位置管理器
class LocationManager: NSObject, CLLocationManagerDelegate {
    private let manager: CLLocationManager
    private var completionHandler: ((LocationResult) -> Void)?
    private var timeoutTimer: DispatchSourceProtocol?
    private let timeout: TimeInterval

    init(timeout: TimeInterval = 30) {
        self.manager = CLLocationManager()
        self.timeout = timeout
        super.init()

        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.pausesLocationUpdatesAutomatically = false
    }

    func fetchLocation(completion: @escaping (LocationResult) -> Void) {
        self.completionHandler = completion

        // 设置超时
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + timeout)
        timer.setEventHandler { [weak self] in
            self?.handleTimeout()
        }
        self.timeoutTimer = timer
        timer.resume()

        // 检查授权状态
        let status = manager.authorizationStatus

        // 添加调试输出
        fputs("DEBUG: Authorization status: \(status.rawValue)\n", stderr)

        switch status {
        case .notDetermined:
            fputs("DEBUG: Requesting authorization...\n", stderr)
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            // 使用 startUpdatingLocation 代替 requestLocation 以获得更好的 macOS 支持
            fputs("DEBUG: Starting location updates...\n", stderr)
            manager.startUpdatingLocation()
        case .denied, .restricted:
            fputs("DEBUG: Access denied\n", stderr)
            cleanup()
            completionHandler?(.denied())
        @unknown default:
            cleanup()
            completionHandler?(.unavailable("未知的位置授权状态"))
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        fputs("DEBUG: didUpdateLocations called\n", stderr)
        guard let location = locations.first else {
            cleanup()
            completionHandler?(.unavailable("无法获取位置数据"))
            return
        }

        cleanup()
        completionHandler?(.success(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            accuracy: location.horizontalAccuracy
        ))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        fputs("DEBUG: didFailWithError: \(error.localizedDescription)\n", stderr)
        let cleError = error as? CLError

        switch cleError?.code {
        case .denied:
            cleanup()
            completionHandler?(.denied())
        case .locationUnknown:
            // 忽略，等待下次更新
            break
        default:
            cleanup()
            completionHandler?(.unavailable(error.localizedDescription))
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        fputs("DEBUG: Authorization changed to: \(status.rawValue)\n", stderr)

        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            fputs("DEBUG: Starting location updates...\n", stderr)
            manager.startUpdatingLocation()
        case .denied, .restricted:
            cleanup()
            completionHandler?(.denied())
        case .notDetermined:
            break // 等待用户响应
        @unknown default:
            cleanup()
            completionHandler?(.unavailable("未知的位置授权状态"))
        }
    }

    private func handleTimeout() {
        cleanup()
        completionHandler?(.timeout())
    }

    private func cleanup() {
        timeoutTimer?.cancel()
        timeoutTimer = nil
        manager.stopUpdatingLocation()
    }
}

// 从命令行参数或环境变量读取超时时间
// 优先使用 CLI 参数（open 命令不传递环境变量）
let timeoutValue: String
if CommandLine.arguments.count > 1, let arg = CommandLine.arguments.last {
    timeoutValue = arg
} else {
    timeoutValue = ProcessInfo.processInfo.environment["LOCATION_TIMEOUT"] ?? "30"
}
let timeout = TimeInterval(timeoutValue) ?? 30

let locationManager = LocationManager(timeout: timeout)

// 使用变量来跟踪完成状态
var isCompleted = false
var finalResult: LocationResult?

locationManager.fetchLocation { result in
    finalResult = result
    isCompleted = true
    // 退出 RunLoop
    CFRunLoopStop(CFRunLoopGetCurrent())
}

// 运行 RunLoop 处理异步事件
let runLoop = RunLoop.current
let startDate = Date()

// 使用 RunLoop.run 在超时时间内等待
while !isCompleted && Date().timeIntervalSince(startDate) < timeout {
    let limit = Date(timeIntervalSinceNow: 0.1)
    runLoop.run(mode: .default, before: limit)
}

let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

do {
    let result = finalResult ?? .timeout()
    let jsonData = try encoder.encode(result)
    if let jsonString = String(data: jsonData, encoding: .utf8) {
        print(jsonString)
    }
} catch {
    let errorResult = LocationResult.unavailable("JSON 编码失败: \(error.localizedDescription)")
    let jsonData = try? encoder.encode(errorResult)
    if let jsonString = String(data: jsonData ?? Data(), encoding: .utf8) {
        print(jsonString)
    }
}
