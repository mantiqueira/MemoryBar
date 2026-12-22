import Foundation

let bytesPerMB: Double = 1_048_576
let bytesPerGB: Double = 1_073_741_824

func formatBytes(_ bytes: Double) -> String {
    bytes < bytesPerGB
        ? String(format: "%.0f MB", bytes / bytesPerMB)
        : String(format: "%.1f GB", bytes / bytesPerGB)
}
