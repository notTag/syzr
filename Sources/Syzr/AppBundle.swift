import Foundation

extension Bundle {
    var isAppBundle: Bool {
        bundleURL.pathExtension == "app"
    }
}
