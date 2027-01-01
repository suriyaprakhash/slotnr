import Foundation
import CoreGraphics

public struct WindowPreSnapState {
    public let originalFrame: CGRect
    public var lastSnappedZone: SnapZone?
    public var lastDesignerZoneID: UUID?
    public var lastDesignerLayoutID: UUID?
    public var lastSnappedFrame: CGRect?
    public var snappedAt: Date
    
    public init(originalFrame: CGRect, lastSnappedZone: SnapZone? = nil, lastDesignerZoneID: UUID? = nil, lastDesignerLayoutID: UUID? = nil, lastSnappedFrame: CGRect? = nil, snappedAt: Date = Date()) {
        self.originalFrame = originalFrame
        self.lastSnappedZone = lastSnappedZone
        self.lastDesignerZoneID = lastDesignerZoneID
        self.lastDesignerLayoutID = lastDesignerLayoutID
        self.lastSnappedFrame = lastSnappedFrame
        self.snappedAt = snappedAt
    }
}

public class WindowHistoryTracker {
    public static let shared = WindowHistoryTracker()
    
    // Keyed by a composite identifier: e.g. "\(bundleId)_\(windowTitle)" or process ID
    private var history: [String: WindowPreSnapState] = [:]
    private let lock = NSLock()
    
    private init() {}
    
    public func recordPreSnapState(for windowKey: String, currentFrame: CGRect, requestedZone: SnapZone, allowsToggle: Bool = true) -> (original: CGRect, shouldToggleBack: Bool) {
        lock.lock()
        defer { lock.unlock() }
        
        if let existing = history[windowKey] {
            // Check if user clicked the same zone again -> toggle back to original size!
            if allowsToggle && existing.lastSnappedZone == requestedZone {
                // Return original frame and toggle
                history.removeValue(forKey: windowKey)
                return (existing.originalFrame, true)
            }
            // Keep original frame, update zone
            var updated = existing
            updated.lastSnappedZone = requestedZone
            updated.lastDesignerZoneID = nil
            updated.lastDesignerLayoutID = nil
            updated.snappedAt = Date()
            history[windowKey] = updated
            return (existing.originalFrame, false)
        } else {
            // First time snapping this window: store current frame as original frame
            let state = WindowPreSnapState(originalFrame: currentFrame, lastSnappedZone: requestedZone, snappedAt: Date())
            history[windowKey] = state
            return (currentFrame, false)
        }

    }

    func recordPreSnapState(for windowKey: String, currentFrame: CGRect, designerLayoutID: UUID, designerZoneID: UUID, allowsToggle: Bool = true) -> (original: CGRect, shouldToggleBack: Bool) {
        lock.lock()
        defer { lock.unlock() }
        if var existing = history[windowKey] {
            if allowsToggle && existing.lastDesignerZoneID == designerZoneID && existing.lastDesignerLayoutID == designerLayoutID {
                history.removeValue(forKey: windowKey)
                return (existing.originalFrame, true)
            }
            existing.lastSnappedZone = nil
            existing.lastDesignerZoneID = designerZoneID
            existing.lastDesignerLayoutID = designerLayoutID
            existing.snappedAt = Date()
            history[windowKey] = existing
            return (existing.originalFrame, false)
        }
        history[windowKey] = WindowPreSnapState(originalFrame: currentFrame, lastDesignerZoneID: designerZoneID, lastDesignerLayoutID: designerLayoutID)
        return (currentFrame, false)
    }

    func restoreState(_ state: WindowPreSnapState?, for windowKey: String) {
        lock.lock()
        defer { lock.unlock() }
        history[windowKey] = state
    }

    func recordAutoAlign(for windowKey: String, currentFrame: CGRect, alignedFrame: CGRect) {
        lock.lock()
        defer { lock.unlock() }
        var state = history[windowKey] ?? WindowPreSnapState(originalFrame: currentFrame)
        state.lastSnappedZone = nil
        state.lastDesignerZoneID = nil
        state.lastDesignerLayoutID = nil
        state.lastSnappedFrame = alignedFrame
        state.snappedAt = Date()
        history[windowKey] = state
    }
    
    public func updateLastSnappedFrame(for windowKey: String, frame: CGRect) {
        lock.lock()
        defer { lock.unlock() }
        if var existing = history[windowKey] {
            existing.lastSnappedFrame = frame
            history[windowKey] = existing
        }
    }
    
    public func getOriginalFrame(for windowKey: String) -> CGRect? {
        lock.lock()
        defer { lock.unlock() }
        return history[windowKey]?.originalFrame
    }
    
    public func removeHistory(for windowKey: String) {
        lock.lock()
        defer { lock.unlock() }
        history.removeValue(forKey: windowKey)
    }
    
    public func getState(for windowKey: String) -> WindowPreSnapState? {
        lock.lock()
        defer { lock.unlock() }
        return history[windowKey]
    }
}
