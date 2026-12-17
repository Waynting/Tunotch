//
//  SpotifyPinEditing.swift
//  Notchly
//
//  Fork feature: pins can be reordered and removed in the island itself.
//  This is drawn in the island rather than with a context menu and system
//  drags: the island window is above the level menus open at, and macOS does
//  not deliver drags to it (see IslandDropCatcher).
//

import AppKit
import SwiftUI

struct SpotifyPinActions {
    let isPinned: (SpotifyQuickItem) -> Bool
    let togglePinned: (SpotifyQuickItem) -> Void
    /// Moves the first pin to where the second one is.
    let move: (SpotifyQuickItem, SpotifyQuickItem) -> Void
}

/// The strip's covers. Dragging a pin sideways moves it; a right-click starts
/// editing, where each cover has a button to unpin it.
struct SpotifyPinStrip: View {
    let items: [SpotifyQuickItem]
    let activeItemID: String?
    let accentColor: Color
    let pins: SpotifyPinActions
    @Binding var isEditing: Bool
    let onSelect: (SpotifyQuickItem) -> Void

    @State private var draggedID: String?
    @State private var dragOffset: CGFloat = 0
    @StateObject private var scroll = HorizontalScrollModel()

    private static let spacing: CGFloat = 5
    private static let stride = SpotifyPlaylistTile.width + spacing
    private let animation = Animation.smooth(duration: 0.22, extraBounce: 0)

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: Self.spacing) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    tile(item)
                        .offset(x: offset(of: item, at: index))
                        .zIndex(item.id == draggedID ? 1 : 0)
                }
            }
            .padding(.horizontal, 1)
            .background(ScrollViewFinder(model: scroll))
        }
        .overlay(alignment: .bottom) {
            // Partly in the island's bottom margin, so the island grows little.
            HorizontalScrollBar(model: scroll)
                .offset(y: HorizontalScrollBar.height + 1)
        }
    }

    private func tile(_ item: SpotifyQuickItem) -> some View {
        let isPinned = pins.isPinned(item)

        return Button {
            guard !isEditing else { return }
            onSelect(item)
        } label: {
            SpotifyPlaylistTile(
                item: item,
                isActive: item.id == activeItemID,
                accentColor: accentColor
            )
        }
        .buttonStyle(IslandControlButtonStyle(pressedScale: 0.94, hoverScale: 1.04))
        .highPriorityGesture(reorderGesture(for: item), including: isPinned ? .all : .subviews)
        .overlay(alignment: .topTrailing) {
            if isEditing {
                badge(item, isPinned: isPinned)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .onSecondaryClick {
            withAnimation(animation) { isEditing.toggle() }
        }
        .accessibilityAction(named: isPinned ? "Unpin" : "Pin") { pins.togglePinned(item) }
        .accessibilityAction(named: "Move earlier") { moveByOne(item, -1) }
        .accessibilityAction(named: "Move later") { moveByOne(item, 1) }
    }

    private func badge(_ item: SpotifyQuickItem, isPinned: Bool) -> some View {
        Button {
            withAnimation(animation) { pins.togglePinned(item) }
        } label: {
            Image(systemName: isPinned ? "xmark" : "pin.fill")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 16, height: 16)
                .background(Circle().fill(.white))
                .overlay(Circle().stroke(.black, lineWidth: 1.5))
                .padding(2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .offset(x: 1, y: -1)
        .accessibilityLabel((isPinned ? "Unpin " : "Pin ") + item.name)
    }

    // MARK: - Reordering

    private func reorderGesture(for item: SpotifyQuickItem) -> some Gesture {
        // Global, because the cover moves along with the pointer.
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in
                draggedID = item.id
                withAnimation(animation) { dragOffset = value.translation.width }
            }
            .onEnded { value in
                withAnimation(animation) {
                    if let index = items.firstIndex(where: { $0.id == item.id }) {
                        let destination = destination(from: index, offset: value.translation.width)
                        if destination != index {
                            pins.move(item, items[destination])
                        }
                    }
                    draggedID = nil
                    dragOffset = 0
                }
            }
    }

    private func destination(from index: Int, offset: CGFloat) -> Int {
        let steps = Int((offset / Self.stride).rounded())
        return min(max(index + steps, 0), items.count - 1)
    }

    /// The dragged cover follows the pointer; those it passes make room.
    private func offset(of item: SpotifyQuickItem, at index: Int) -> CGFloat {
        guard let origin = items.firstIndex(where: { $0.id == draggedID }) else { return 0 }
        if index == origin {
            return min(max(dragOffset, -CGFloat(origin) * Self.stride), CGFloat(items.count - 1 - origin) * Self.stride)
        }
        let destination = destination(from: origin, offset: dragOffset)
        if index > origin, index <= destination { return -Self.stride }
        if index < origin, index >= destination { return Self.stride }
        return 0
    }

    private func moveByOne(_ item: SpotifyQuickItem, _ step: Int) {
        guard let index = items.firstIndex(where: { $0.id == item.id }),
              items.indices.contains(index + step), pins.isPinned(item) else { return }
        pins.move(item, items[index + step])
    }
}

// MARK: - Right-click

extension View {
    /// Runs `action` on a right-click or Control-click.
    func onSecondaryClick(_ action: @escaping () -> Void) -> some View {
        overlay(SecondaryClickCatcher(action: action))
    }
}

private struct SecondaryClickCatcher: NSViewRepresentable {
    let action: () -> Void

    func makeNSView(context: Context) -> SecondaryClickView {
        let view = SecondaryClickView()
        view.action = action
        return view
    }

    func updateNSView(_ view: SecondaryClickView, context: Context) {
        view.action = action
    }

    static func dismantleNSView(_ view: SecondaryClickView, coordinator: ()) {
        view.stop()
    }
}

/// Watches for the click instead of taking part in hit testing, so ordinary
/// clicks, hovering and scrolling reach the views below.
private final class SecondaryClickView: NSView {
    var action: (() -> Void)?
    private var monitor: Any?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stop()
        guard window != nil else { return }

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { [weak self] event in
            guard let self, let window = self.window, event.window === window,
                  event.type == .rightMouseDown || event.modifierFlags.contains(.control) else { return event }
            // Covers can be scrolled out of view, so being inside the bounds is
            // not enough; and the visible rect can reach beyond the bounds.
            let point = self.convert(event.locationInWindow, from: nil)
            guard self.bounds.contains(point), self.visibleRect.contains(point) else { return event }
            self.action?()
            return nil
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }
}

extension SpotifyWebAPIManager {
    var pinActions: SpotifyPinActions {
        SpotifyPinActions(
            isPinned: { self.isPinned($0) },
            togglePinned: { self.togglePinned($0) },
            move: { self.movePinned($0, to: $1) }
        )
    }
}
