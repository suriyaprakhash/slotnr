import AppKit

struct DesignerDisplayInfo: Identifiable, Equatable {
    let id: String
    let name: String
    let resolutions: [DesignerResolution]

    init(id: String, name: String, logical: DesignerResolution, pixels: DesignerResolution?) {
        self.id = id
        self.name = name
        var supported = [logical]
        if var pixels {
            if (logical.width < logical.height && pixels.width > pixels.height)
                || (logical.width > logical.height && pixels.width < pixels.height) {
                swap(&pixels.width, &pixels.height)
            }
            if !supported.contains(pixels) {
                supported.append(pixels)
            }
        }
        self.resolutions = supported
    }

    func matches(_ resolution: DesignerResolution) -> Bool {
        resolutions.contains(resolution)
    }
}

enum DesignerDisplayManager {
    static func connectedDisplays() -> [DesignerDisplayInfo] {
        NSScreen.screens.enumerated().map { index, screen in
            let logical = DesignerResolution(width: Int(screen.frame.width.rounded()),
                                             height: Int(screen.frame.height.rounded()))
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            let mode = number.flatMap { CGDisplayCopyDisplayMode($0.uint32Value) }
            let pixels = mode.map { DesignerResolution(width: $0.pixelWidth, height: $0.pixelHeight) }
            return DesignerDisplayInfo(id: number?.stringValue ?? "screen-\(index)",
                                       name: screen.localizedName, logical: logical, pixels: pixels)
        }
    }
}
