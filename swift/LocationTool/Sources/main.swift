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

        switch status {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            cleanup()
            completionHandler?(.denied())
        @unknown default:
            cleanup()
            completionHandler?(.unavailable("未知的位置授权状态"))
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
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

        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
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

// 从环境变量读取超时时间
let timeoutValue = ProcessInfo.processInfo.environment["LOCATION_TIMEOUT"] ?? "30"
let timeout = TimeInterval(timeoutValue) ?? 30

let locationManager = LocationManager(timeout: timeout)

// 使用信号量阻塞等待异步结果
let semaphore = DispatchSemaphore(value: 0)
var finalResult: LocationResult?

locationManager.fetchLocation { result in
    finalResult = result
    semaphore.signal()
}

// 运行 RunLoop 处理异步事件
let runLoop = RunLoop.current
let timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
    // 保持 RunLoop 活跃
}

// 等待结果（带超时保护）
let timeoutResult = semaphore.wait(timeout: .now() + timeout + 1)

runLoop.run(until: Date())
timer.invalidate()

let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

do {
    let jsonData = try encoder.encode(finalResult ?? .timeout())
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
