import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let appModel = AppModel()

    private var petWindow: NSWindow?
    private var panelWindow: NSWindow?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        configureStatusItem()
        showPetWindow()
    }

    func applicationWillTerminate(_ notification: Notification) {
        appModel.cancelWork()
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.title = "Ot"

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Show Otter", action: #selector(showPetFromMenu), keyEquivalent: "o"))
        menu.addItem(NSMenuItem(title: "Open Chat", action: #selector(openPanelFromMenu), keyEquivalent: "c"))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    private func showPetWindow() {
        if let petWindow {
            petWindow.makeKeyAndOrderFront(nil)
            return
        }

        let view = PetWindowView(
            onOpenPanel: { [weak self] in self?.showPanel() }
        )
        .environmentObject(appModel)

        let hosting = DraggableHostingView(rootView: view)
        let window = DraggablePetWindow(
            contentRect: NSRect(x: 96, y: 520, width: 220, height: 240),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = hosting
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.onDragStateChanged = { [weak self] isDragging in
            self?.appModel.isDraggingPet = isDragging
        }
        hosting.onDragStateChanged = window.onDragStateChanged
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.ignoresMouseEvents = false
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        petWindow = window
    }

    private func showPanel() {
        if let panelWindow {
            NSApp.activate(ignoringOtherApps: true)
            panelWindow.makeKeyAndOrderFront(nil)
            return
        }

        let view = ChatPanelView()
            .environmentObject(appModel)

        let window = NSWindow(
            contentRect: NSRect(x: 340, y: 360, width: 520, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Otter Pet"
        window.contentView = NSHostingView(rootView: view)
        window.isReleasedWhenClosed = false
        window.level = .normal
        window.makeKeyAndOrderFront(nil)
        panelWindow = window
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showPetFromMenu() {
        showPetWindow()
    }

    @objc private func openPanelFromMenu() {
        showPanel()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

final class DraggablePetWindow: NSWindow {
    var onDragStateChanged: ((Bool) -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class DraggableHostingView<Content: View>: NSHostingView<Content> {
    var onDragStateChanged: ((Bool) -> Void)?

    private var dragStartWindowOrigin: CGPoint?
    private var dragStartMouseLocation: CGPoint?
    private var didDrag = false

    override func mouseDown(with event: NSEvent) {
        dragStartWindowOrigin = window?.frame.origin
        dragStartMouseLocation = event.locationInWindow
        didDrag = false
        super.mouseDown(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window,
              let startOrigin = dragStartWindowOrigin,
              let startMouse = dragStartMouseLocation else {
            super.mouseDragged(with: event)
            return
        }

        if !didDrag {
            didDrag = true
            onDragStateChanged?(true)
        }

        let currentMouseOnScreen = window.convertPoint(toScreen: event.locationInWindow)
        let startMouseOnScreen = window.convertPoint(toScreen: startMouse)
        let delta = CGPoint(
            x: currentMouseOnScreen.x - startMouseOnScreen.x,
            y: currentMouseOnScreen.y - startMouseOnScreen.y
        )
        window.setFrameOrigin(CGPoint(x: startOrigin.x + delta.x, y: startOrigin.y + delta.y))
    }

    override func mouseUp(with event: NSEvent) {
        if didDrag {
            onDragStateChanged?(false)
        } else {
            super.mouseUp(with: event)
        }
        dragStartWindowOrigin = nil
        dragStartMouseLocation = nil
        didDrag = false
    }
}
