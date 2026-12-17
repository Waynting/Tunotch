//
//  HorizontalScrollBar.swift
//  Notchly
//
//  Fork feature: a slim scroll bar that stays visible. The system's own fades
//  out and would cover the titles in the playlist strip.
//

import AppKit
import Combine
import SwiftUI

/// Follows and moves the scroll view that `ScrollViewFinder` is placed in.
final class HorizontalScrollModel: ObservableObject {
    @Published private(set) var offset: CGFloat = 0
    @Published private(set) var contentWidth: CGFloat = 0
    @Published private(set) var visibleWidth: CGFloat = 0

    private weak var scrollView: NSScrollView?
    private var subscriptions: Set<AnyCancellable> = []

    var maxOffset: CGFloat { max(contentWidth - visibleWidth, 0) }
    var isScrollable: Bool { maxOffset > 1 }

    func attach(to scrollView: NSScrollView?) {
        guard scrollView !== self.scrollView else { return }
        self.scrollView = scrollView
        subscriptions = []
        guard let scrollView, let content = scrollView.documentView else { return }

        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.contentView.postsFrameChangedNotifications = true
        content.postsFrameChangedNotifications = true
        let center = NotificationCenter.default
        center.publisher(for: NSView.boundsDidChangeNotification, object: scrollView.contentView)
            .merge(with: center.publisher(for: NSView.frameDidChangeNotification, object: scrollView.contentView))
            .merge(with: center.publisher(for: NSView.frameDidChangeNotification, object: content))
            // Not during the layout pass that caused the change.
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.update() }
            .store(in: &subscriptions)
        DispatchQueue.main.async { [weak self] in self?.update() }
    }

    func scroll(to offset: CGFloat) {
        guard let scrollView else { return }
        let x = min(max(offset, 0), maxOffset)
        scrollView.contentView.scroll(to: NSPoint(x: x, y: scrollView.contentView.bounds.origin.y))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    private func update() {
        guard let scrollView, let content = scrollView.documentView else { return }
        let visible = scrollView.contentView.bounds
        if offset != visible.origin.x { offset = visible.origin.x }
        if visibleWidth != visible.width { visibleWidth = visible.width }
        if contentWidth != content.frame.width { contentWidth = content.frame.width }
    }
}

/// Goes into the background of a scroll view's content.
struct ScrollViewFinder: NSViewRepresentable {
    let model: HorizontalScrollModel

    func makeNSView(context: Context) -> FinderView {
        let view = FinderView()
        view.model = model
        return view
    }

    func updateNSView(_ view: FinderView, context: Context) {}

    final class FinderView: NSView {
        weak var model: HorizontalScrollModel?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.model?.attach(to: self.enclosingScrollView)
            }
        }
    }
}

struct HorizontalScrollBar: View {
    /// Taller than what is drawn, so that it is easy to grab.
    static let height: CGFloat = 12

    @ObservedObject var model: HorizontalScrollModel

    @State private var isHovered = false
    /// Where in the thumb it was grabbed, while it is being dragged.
    @State private var grabOffset: CGFloat?

    private var isActive: Bool { isHovered || grabOffset != nil }

    var body: some View {
        GeometryReader { geometry in
            if model.isScrollable {
                let width = geometry.size.width
                let thumb = max(width * model.visibleWidth / model.contentWidth, 28)
                let travel = width - thumb
                let x = travel * min(max(model.offset / model.maxOffset, 0), 1)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(0.12))
                    Capsule()
                        .fill(.white.opacity(isActive ? 0.75 : 0.42))
                        .frame(width: thumb)
                        .offset(x: x)
                }
                .frame(height: isActive ? 5 : 3)
                .frame(height: Self.height)
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let start = value.startLocation.x
                            // Pressing beside the thumb brings its middle there.
                            let grab = grabOffset ?? ((x...(x + thumb)).contains(start) ? start - x : thumb / 2)
                            grabOffset = grab
                            model.scroll(to: (value.location.x - grab) / max(travel, 1) * model.maxOffset)
                        }
                        .onEnded { _ in grabOffset = nil }
                )
                .animation(.easeOut(duration: 0.15), value: isActive)
            }
        }
        .frame(height: Self.height)
        .accessibilityHidden(true)
    }
}
