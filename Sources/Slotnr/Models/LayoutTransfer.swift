import Foundation

enum LayoutTransferError: LocalizedError, Equatable {
    case invalidJSON
    case unsupportedFormat
    case unsupportedVersion(Int)
    case invalidContents
    case slotLimitReached

    var errorDescription: String? {
        switch self {
        case .invalidJSON:
            return "The selected file is not valid JSON."
        case .unsupportedFormat:
            return "This file is not a Slotnr layout export."
        case .unsupportedVersion(let version):
            return "This export uses unsupported format version \(version)."
        case .invalidContents:
            return "The export is missing required layout data or contains invalid values."
        case .slotLimitReached:
            return "The import exceeds the 25 workspace limit."
        }
    }
}

struct SlotLayoutExport: Codable {
    static let format = "slotnr-layout-export"
    static let type = "workspaces"
    static let currentVersion = 1

    var format: String = SlotLayoutExport.format
    var type: String = SlotLayoutExport.type
    var version: Int = SlotLayoutExport.currentVersion
    var layouts: [LayoutSlot]
}

struct DesignerLayoutExport: Codable, Equatable {
    static let format = "slotnr-layout-export"
    static let type = "layout-templates"
    static let currentVersion = 1

    var format: String = DesignerLayoutExport.format
    var type: String = DesignerLayoutExport.type
    var version: Int = DesignerLayoutExport.currentVersion
    var layouts: [DesignerLayout]
}
