import Foundation
import SwiftUI

final class AppSettings: ObservableObject {
    @AppStorage("showReadings") var showReadings = true
}
