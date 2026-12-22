import Foundation

enum AppConfig {
    /// Change this to your Aliyun HTTPS origin before installing on a phone.
    static let baseURL = URL(string: "http://127.0.0.1:8000")!
    static let accessToken = "dev-token"
}
