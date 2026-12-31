import Cocoa
import SwiftUI

struct DragPreviewVisibility {
    private(set) var isPresented = false
    private var generation = 0

    mutating func show() -> Bool {
        guard !isPresented else { return false }
        isPresented = true
        generation += 1
        return true
    }

    mutating func hide() -> Int? {
        guard isPresented else { return nil }
        isPresented = false
        generation += 1
        return generation
    }

    func shouldFinishHiding(_ token: Int) -> Bool {
        !isPresented && generation == token
    }
}

public class HUDOverlay {
    public static let shared = HUDOverlay()
    
    private var hudPanel: NSPanel?
    private var dismissWorkItem: DispatchWorkItem?
    private var dragSnapPanel: NSPanel?
    private var dragSnapState: DragSnapOverlayState?
    private var dragPreviewVisibility = DragPreviewVisibility()
    
    private init() {}
    
    public func show(message: String, icon: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.dismissWorkItem?.cancel()
            
            if self.hudPanel == nil {
                let panel = NSPanel(
                    contentRect: NSRect(x: 0, y: 0, width: 260, height: 130),
                    styleMask: [.borderless, .nonactivatingPanel],
                    backing: .buffered,
                    defer: false
                )
                panel.level = .floating
                panel.isOpaque = false
                panel.backgroundColor = .clear
                panel.hasShadow = true
                panel.isMovableByWindowBackground = false
                self.hudPanel = panel
            }
            
            guard let panel = self.hudPanel else { return }
            
            let contentView = NSHostingView(
                rootView: HUDContentView(message: message, icon: icon)
            )
            panel.contentView = contentView
            
            if let screen = NSScreen.main {
                let screenRect = screen.visibleFrame
                let x = screenRect.origin.x + (screenRect.width - 260) / 2.0
                let y = screenRect.origin.y + (screenRect.height - 130) / 2.0
                panel.setFrame(NSRect(x: x, y: y, width: 260, height: 130), display: true)
            }
            
            panel.alphaValue = 0.0
            panel.orderFrontRegardless()
            
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.15
                panel.animator().alphaValue = 1.0
            }
            
            let workItem = DispatchWorkItem { [weak self] in
                guard let self = self, let panel = self.hudPanel else { return }
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = 0.25
                    panel.animator().alphaValue = 0.0
                }, completionHandler: {
                    panel.orderOut(nil)
                })
            }
            self.dismissWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: workItem)
        }
    }

    public func showDragPreview(on screen: NSScreen, zones: [CGRect], highlightedZone: CGRect?, layoutName: String?,
                                showsBasicGrid: Bool = false, selectedBasicZone: SnapZone? = nil) {
        showDragPreview(on: screen, zones: zones, highlightedZone: highlightedZone, layoutName: layoutName,
                        grid: showsBasicGrid ? .basic : nil,
                        selectedIndex: selectedBasicZone.flatMap { SnapZone.allCases.firstIndex(of: $0) })
    }

    func showDragGridPreview(on screen: NSScreen, highlightedZone: CGRect?, layoutName: String?,
                             layout: WindowManager.MagneticDragLayout, selectedIndex: Int?) {
        showDragPreview(on: screen, zones: highlightedZone.map { [$0] } ?? [],
                        highlightedZone: highlightedZone, layoutName: layoutName,
                        grid: layout, selectedIndex: selectedIndex)
    }

    private func showDragPreview(on screen: NSScreen, zones: [CGRect], highlightedZone: CGRect?, layoutName: String?,
                                 grid: WindowManager.MagneticDragLayout?, selectedIndex: Int?) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let state: DragSnapOverlayState
            if let existing = self.dragSnapState {
                state = existing
            } else {
                state = DragSnapOverlayState()
                self.dragSnapState = state
            }
            state.zones = zones
            state.highlightedZone = highlightedZone
            state.layoutName = layoutName
            state.grid = grid
            state.selectedIndex = selectedIndex
            state.isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua

            if self.dragSnapPanel == nil {
                let panel = NSPanel(
                    contentRect: screen.frame,
                    styleMask: [.borderless, .nonactivatingPanel],
                    backing: .buffered,
                    defer: false
                )
                panel.isOpaque = false
                panel.backgroundColor = .clear
                panel.hasShadow = false
                panel.level = .statusBar
                panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
                panel.ignoresMouseEvents = true
                panel.isMovable = false
                panel.contentView = NSHostingView(rootView: DragSnapOverlayView(state: state))
                self.dragSnapPanel = panel
            }
            guard let panel = self.dragSnapPanel else { return }
            panel.setFrame(screen.frame, display: true)
            let shouldShow = self.dragPreviewVisibility.show()
            if shouldShow && !panel.isVisible {
                panel.alphaValue = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 1 : 0
            }
            panel.orderFrontRegardless()
            if shouldShow {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.18
                    panel.animator().alphaValue = 1
                }
            }
        }
    }

    public func hideDragPreview() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let panel = self.dragSnapPanel,
                  let token = self.dragPreviewVisibility.hide() else { return }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.1
                panel.animator().alphaValue = 0
            }, completionHandler: { [weak self, weak panel] in
                guard let self, self.dragPreviewVisibility.shouldFinishHiding(token) else { return }
                panel?.orderOut(nil)
            })
        }
    }

    private final class DragSnapOverlayState: ObservableObject {
        @Published var zones: [CGRect] = []
        @Published var highlightedZone: CGRect?
        @Published var layoutName: String?
        @Published var grid: WindowManager.MagneticDragLayout?
        @Published var selectedIndex: Int?
        @Published var isDark = false
    }

    private struct DragSnapOverlayView: View {
        @ObservedObject var state: DragSnapOverlayState
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        private var gridIdentity: String? {
            switch state.grid {
            case .basic: return "basic"
            case .custom(let layout): return layout.id.uuidString
            case nil: return nil
            }
        }

        var body: some View {
            ZStack {
                Color.black.opacity(0.16)
                    .ignoresSafeArea()

                GeometryReader { proxy in
                    ZStack {
                        ForEach(Array(state.zones.enumerated()), id: \.offset) { item in
                            let rect = convertedRect(item.element, in: proxy.size)
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(state.isDark ? Color.white.opacity(0.58) : Color.black.opacity(0.8), lineWidth: state.isDark ? 1 : 2)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(state.isDark
                                              ? Color.white.opacity(rect == state.highlightedZone ? 0.22 : 0.05)
                                              : Color.black.opacity(rect == state.highlightedZone ? 0.24 : 0.12))
                                )
                                .frame(width: max(0, rect.width), height: max(0, rect.height))
                                .position(x: rect.midX, y: rect.midY)
                        }
                    }
                }

                if let layout = state.grid {
                    GeometryReader { proxy in
                        let frames = DragSnapGrid.frames(count: layout.zoneCount, in: proxy.size)
                        if !frames.isEmpty {
                            let grid = frames.reduce(CGRect.null) { $0.union($1) }
                                .insetBy(dx: -DragSnapGrid.padding, dy: -DragSnapGrid.padding)
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.slotnrCardBg(state.isDark ? .dark : .light))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color.slotnrBorder(state.isDark ? .dark : .light), lineWidth: 1)
                                )
                                .shadow(color: .black.opacity(0.22), radius: 12, y: 4)
                                .frame(width: grid.width, height: grid.height)
                                .position(x: grid.midX, y: grid.midY)
                            ForEach(0..<layout.zoneCount, id: \.self) { index in
                                let frame = frames[index]
                                let selected = state.selectedIndex == index
                                Group {
                                    switch layout {
                                    case .basic:
                                        SnapZoneDiagram(zone: SnapZone.allCases[index], width: 30, height: 20, isActive: selected)
                                    case .custom(let custom):
                                        DesignerZoneThumbnail(zone: custom.zones[index], index: index, isActive: selected)
                                            .frame(width: 30, height: 20)
                                    }
                                }
                                    .environment(\.colorScheme, state.isDark ? .dark : .light)
                                    .frame(width: frame.width, height: frame.height)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(selected ? Color.slotnrBlue.opacity(0.16) : Color.clear)
                                    )
                                    .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: selected)
                                    .position(x: frame.midX, y: frame.midY)
                            }
                            .id(gridIdentity)
                            .transition(.opacity)
                        }
                    }
                }

                if let layoutName = state.layoutName {
                    VStack {
                        Text(layoutName)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundColor(state.isDark ? .white : .black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(.ultraThinMaterial).opacity(0.9))
                            .contentTransition(.opacity)
                            .padding(.top, 14)
                        Spacer()
                    }
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: state.highlightedZone)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: gridIdentity)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: state.layoutName)
        }

        private func convertedRect(_ rect: CGRect, in size: CGSize) -> CGRect {
            CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height)
        }
    }
}

private struct HUDContentView: View {
    let message: String
    let icon: String
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 38, weight: .semibold))
                .foregroundColor(.white)
            
            Text(message)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(width: 260, height: 130)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                )
        )
        .shadow(color: Color.black.opacity(0.35), radius: 20, x: 0, y: 10)
    }
}
