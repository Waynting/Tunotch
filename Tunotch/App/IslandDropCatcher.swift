//
//  IslandDropCatcher.swift
//  Tunotch
//
//  Fork feature: receives what is dragged onto the notch. macOS offers drags
//  only to windows below the dragging level in an ordinary space, so the island
//  window, which is above the lock screen, never gets them. This invisible
//  window lies at the same place, and only while something is being dragged:
//  the rest of the time it would swallow clicks on the menu bar.
//

import AppKit

@MainActor
final class IslandDropCatcher {
    private let model: IslandPinDropModel
    /// Where to catch drags, or nil while the island is not on screen.
    private let frame: () -> NSRect?
    private var monitor: Any?
    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?
    private var dragChangeCount = NSPasteboard(name: .drag).changeCount
    /// How many drag events of the current press have been checked. The drag
    /// pasteboard is filled only once a drag has really started, a few events in,
    /// so the first events are all checked and later ones only now and then.
    private var checkedDragEvents = 0
    private static let eagerDragChecks = 30
    private static let laterDragCheckInterval = 10

    init(model: IslandPinDropModel, frame: @escaping () -> NSRect?) {
        self.model = model
        self.frame = frame
    }

    func start() {
        guard monitor == nil else { return }
        // Mouse events, unlike key events, need no Accessibility permission.
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            let type = event.type
            MainActor.assumeIsolated {
                self?.handle(type)
            }
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        hide()
    }

    private func handle(_ type: NSEvent.EventType) {
        switch type {
        case .leftMouseDown:
            dragChangeCount = NSPasteboard(name: .drag).changeCount
            checkedDragEvents = 0
            hide()
        case .leftMouseDragged:
            // Fork: upstream read the drag pasteboard on every drag event, for
            // every drag anywhere on screen (moving windows, selecting text).
            checkedDragEvents += 1
            let isEager = checkedDragEvents <= Self.eagerDragChecks
            guard isEager || checkedDragEvents.isMultiple(of: Self.laterDragCheckInterval) else { return }
            showIfDragging()
        case .leftMouseUp:
            // The drop is delivered after the button is released.
            hideTask?.cancel()
            hideTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                self?.hide()
            }
        default:
            break
        }
    }

    private func showIfDragging() {
        // The frame comes first: it costs nothing, and without an island to
        // drop on there is no reason to read the drag pasteboard at all.
        guard panel?.isVisible != true, let frame = frame() else { return }
        let pasteboard = NSPasteboard(name: .drag)
        // Starting a drag writes to this pasteboard; moving a window does not.
        guard pasteboard.changeCount != dragChangeCount,
              pasteboard.availableType(from: [.URL, .string]) != nil else { return }

        hideTask?.cancel()
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
    }

    private func hide() {
        hideTask?.cancel()
        hideTask = nil
        panel?.orderOut(nil)
        model.setTargeted(false)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        // Set explicitly: by default macOS passes over fully transparent windows.
        panel.ignoresMouseEvents = false
        panel.isReleasedWhenClosed = false
        panel.level = .init(rawValue: Int(CGWindowLevelForKey(.draggingWindow)) - 1)
        panel.collectionBehavior = [.fullScreenAuxiliary, .stationary, .canJoinAllSpaces, .ignoresCycle]
        panel.contentView = IslandDropView(model: model)
        return panel
    }
}

private final class IslandDropView: NSView {
    private let model: IslandPinDropModel

    init(model: IslandPinDropModel) {
        self.model = model
        super.init(frame: .zero)
        registerForDraggedTypes([.URL, .string])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let operation = operation(for: sender)
        if !operation.isEmpty {
            model.setTargeted(true)
        }
        return operation
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        operation(for: sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        model.setTargeted(false)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let links = SpotifyLink.links(in: text(of: sender))
        return model.drop(links)
    }

    /// Songs and artists are taken as well, to say that they cannot be pinned.
    /// Anything that is not from Spotify is left alone.
    private func operation(for sender: NSDraggingInfo) -> NSDragOperation {
        guard model.phase != .pinning, SpotifyLink.mentionsSpotify(text(of: sender)) else { return [] }
        let allowed = sender.draggingSourceOperationMask
        return [.copy, .link, .generic].first { allowed.contains($0) } ?? []
    }

    private func text(of sender: NSDraggingInfo) -> String {
        (sender.draggingPasteboard.pasteboardItems ?? [])
            .flatMap { [$0.string(forType: .string), $0.string(forType: .URL)] }
            .compactMap { $0 }
            .joined(separator: "\n")
    }
}
