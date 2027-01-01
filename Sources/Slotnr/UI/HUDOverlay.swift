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

    func showDragGridPreview(on screen: NSScreen, highlightedZone: CGRect?, layoutName: String, zoneName: String?,
                             layout: WindowManager.MagneticDragLayout, selectedIndex: Int?) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let state: DragSnapOverlayState
            if let existing = self.dragSnapState {
                state = existing
            } else {
                state = DragSnapOverlayState()
                self.dragSnapState = state
            }
            state.highlightedZone = highlightedZone
            let settings = AppSettings.shared
            state.title = settings.dragShowsTitle
                ? [layoutName, zoneName].compactMap { $0 }.joined(separator: " · ")
                : nil
            state.screenBlur = CGFloat(settings.dragScreenBlur) / 100
            state.zoneBlur = CGFloat(settings.dragZoneBlur) / 100
            // Keeps the title clear of the menu bar and the camera housing.
            state.topInset = screen.frame.maxY - screen.visibleFrame.maxY
            state.grid = layout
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
            panel.appearance = NSApp.effectiveAppearance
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
        @Published var highlightedZone: CGRect?
        @Published var title: String?
        @Published var screenBlur: CGFloat = 0
        @Published var zoneBlur: CGFloat = 0
        @Published var topInset: CGFloat = 0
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
                VisualEffectView(material: .fullScreenUI, opacity: state.screenBlur)

                ZStack {
                    if let rect = state.highlightedZone {
                        VisualEffectView(material: .fullScreenUI, cornerRadius: 16, opacity: state.zoneBlur)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .strokeBorder(Color.white.opacity(state.isDark ? 0.35 : 0.8), lineWidth: 1.5)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .strokeBorder(Color.black.opacity(0.18), lineWidth: 0.5)
                            )
                            .frame(width: max(0, rect.width), height: max(0, rect.height))
                            .position(x: rect.midX, y: rect.midY)
                            .transition(.opacity)
                    }
                }

                if let layout = state.grid {
                    GeometryReader { proxy in
                        let frames = DragSnapGrid.frames(count: layout.zoneCount, in: proxy.size)
                        if !frames.isEmpty {
                            let grid = frames.reduce(CGRect.null) { $0.union($1) }
                                .insetBy(dx: -DragSnapGrid.padding, dy: -DragSnapGrid.padding)
                            VisualEffectView(material: .popover, cornerRadius: 14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
                                        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                                )
                                .frame(width: grid.width, height: grid.height)
                                .position(x: grid.midX, y: grid.midY)
                            ForEach(0..<layout.zoneCount, id: \.self) { index in
                                let frame = frames[index]
                                let selected = state.selectedIndex == index
                                Group {
                                    switch layout {
                                    case .basic:
                                        zoneGlyph(SnapZone.allCases[index], selected: selected)
                                    case .custom(let custom):
                                        DesignerZoneThumbnail(zone: custom.zones[index], index: index, isActive: selected)
                                            .frame(width: 30, height: 20)
                                    }
                                }
                                    .frame(width: frame.width, height: frame.height)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(Color.primary.opacity(selected ? 0.12 : 0))
                                    )
                                    .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: selected)
                                    .position(x: frame.midX, y: frame.midY)
                            }
                            .id(gridIdentity)
                            .transition(.opacity)
                        }
                    }
                }

                if let title = state.title {
                    VStack {
                        Text(title)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(VisualEffectView(material: .popover, cornerRadius: 16))
                            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
                            .padding(.top, state.topInset + 12)
                        Spacer()
                    }
                }
            }
            .ignoresSafeArea()
            .environment(\.colorScheme, state.isDark ? .dark : .light)
            .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86), value: state.highlightedZone)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: gridIdentity)
        }

        private func zoneGlyph(_ zone: SnapZone, selected: Bool) -> some View {
            let area = CGRect(x: 2.5, y: 2.5, width: 25, height: 15)
            let part = zone.normalizedPreviewRect
            return ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.45), lineWidth: 1)
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(selected ? Color.accentColor : Color.primary.opacity(0.55))
                    .frame(width: area.width * part.width, height: area.height * part.height)
                    .offset(x: area.minX + area.width * part.minX, y: area.minY + area.height * part.minY)
            }
            .frame(width: 30, height: 20)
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
