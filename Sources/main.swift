import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    private var item: NSStatusItem!
    private var popover: NSPopover?
    private var window: NSWindow?
    private let player = Player()
    private let art = ArtStore()
    private var fullScreenActivity: NSObjectProtocol?
    private var bag = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ note: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        NSApp.mainMenu = makeMainMenu()

        player.$isPlaying.combineLatest(player.$current, player.$trackTitle)
            .receive(on: RunLoop.main)
            .sink { [weak self] playing, station, title in self?.updateIcon(playing, station, title) }
            .store(in: &bag)
        player.$current.combineLatest(player.$trackTitle)
            .receive(on: RunLoop.main)
            .sink { [weak self] s, t in self?.art.update(s, track: t) }
            .store(in: &bag)

        // Refresh Lofi Girl + NCS lists in the background, at most twice a day.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.player.refreshLists() }

        // Debug / bench hooks (see README "Measuring it yourself"):
        //   HUM_PLAY=genre[:index]  start playback at launch ("none" = stay idle)
        //   HUM_POPOVER=1 / HUM_WINDOW=1  open the popover / viewer and keep it open
        //   HUM_SNAPSHOT=path.png [HUM_SNAP_AT=secs]  save a PNG of it, then close it
        let env = ProcessInfo.processInfo.environment
        let snapping = env["HUM_SNAPSHOT"] != nil
        let snapAt = Double(env["HUM_SNAP_AT"] ?? "") ?? 5
        if let arg = env["HUM_PLAY"] {
            let parts = arg.split(separator: ":")
            if let g = player.genres.first(where: { $0.id == parts[0] }) {
                let i = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
                if g.stations.indices.contains(i) { player.play(g.stations[i]) }
            }
            if env["HUM_POPOVER"] != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.clicked() }
                if snapping {
                    DispatchQueue.main.asyncAfter(deadline: .now() + snapAt) { [weak self] in
                        self?.snapshot(self?.popover?.contentViewController?.view.window?.contentView)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + snapAt + 2) { [weak self] in self?.popover?.performClose(nil) }
                }
            }
            if env["HUM_WINDOW"] != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.showWindow() }
                if snapping {
                    DispatchQueue.main.asyncAfter(deadline: .now() + snapAt) { [weak self] in
                        self?.snapshot(self?.window?.contentView)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + snapAt + 2) { [weak self] in self?.window?.performClose(nil) }
                }
            }
        }
    }

    private func updateIcon(_ playing: Bool, _ s: Station?, _ title: String?) {
        item.button?.image = playing ? Self.iconPlaying : Self.iconPaused
        item.button?.appearsDisabled = false
        item.button?.toolTip = s.map { playing ? "\($0.name)\(title.map { " · \($0)" } ?? "")" : "Paused: \($0.name)" } ?? "Hum"
    }

    // Opening Hum again from Spotlight, Finder or the Dock shows the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let m = NSMenu()
        m.addItem(withTitle: player.isPlaying ? "Pause" : "Play", action: #selector(menuToggle), keyEquivalent: "")
        m.addItem(withTitle: "Next", action: #selector(menuNext), keyEquivalent: "")
        m.addItem(withTitle: "Previous", action: #selector(menuPrevious), keyEquivalent: "")
        return m
    }

    // MARK: Window

    @objc func showWindow() {
        popover?.performClose(nil)
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 720),
                             styleMask: [], backing: .buffered, defer: true)
            let host = NSHostingController(rootView: ViewerView(
                p: player, art: art,
                onChrome: { [weak w] show in
                    // Fade the traffic lights with the rest of the controls.
                    guard let bar = w?.standardWindowButton(.closeButton)?.superview else { return }
                    NSAnimationContext.runAnimationGroup { $0.duration = show ? 0.25 : 0.6; bar.animator().alphaValue = show ? 1 : 0 }
                },
                toggleFullScreen: { [weak w] in w?.toggleFullScreen(nil) }))
            host.sizingOptions = []
            w.contentViewController = host
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.title = "Hum"
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.backgroundColor = .black
            w.collectionBehavior = [.fullScreenPrimary]
            w.setContentSize(NSSize(width: 1100, height: 720))
            w.contentMinSize = NSSize(width: 560, height: 460)
            if !w.setFrameUsingName("HumMain") { w.center() }
            w.setFrameAutosaveName("HumMain")
            window = w
            art.demand += 1
        }
        // Dock icon and app menu only while the window exists.
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === window else { return }
        window?.contentViewController = nil
        window = nil
        art.demand -= 1
        endFullScreenActivity()
        NSApp.setActivationPolicy(.accessory)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { _ = malloc_zone_pressure_relief(nil, 0) }
    }

    // Keep the display awake while the viewer fills a screen (second-screen use).
    func windowDidEnterFullScreen(_ notification: Notification) {
        guard fullScreenActivity == nil else { return }
        fullScreenActivity = ProcessInfo.processInfo.beginActivity(
            options: [.idleDisplaySleepDisabled, .userInitiatedAllowingIdleSystemSleep], reason: "Hum full-screen viewer")
    }

    func windowDidExitFullScreen(_ notification: Notification) { endFullScreenActivity() }

    private func endFullScreenActivity() {
        if let a = fullScreenActivity { ProcessInfo.processInfo.endActivity(a) }
        fullScreenActivity = nil
    }

    @objc private func menuToggle() { player.toggle() }
    @objc private func menuNext() { player.next() }
    @objc private func menuPrevious() { player.previous() }

    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()
        func sub(_ title: String, _ items: [NSMenuItem]) {
            let host = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let m = NSMenu(title: title)
            items.forEach(m.addItem)
            host.submenu = m
            main.addItem(host)
        }
        func mi(_ t: String, _ a: Selector?, _ k: String = "", _ mods: NSEvent.ModifierFlags = .command,
                target: AnyObject? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: t, action: a, keyEquivalent: k)
            i.keyEquivalentModifierMask = mods
            i.target = target
            return i
        }
        let arrowR = String(Character(UnicodeScalar(NSRightArrowFunctionKey)!))
        let arrowL = String(Character(UnicodeScalar(NSLeftArrowFunctionKey)!))
        sub("Hum", [
            mi("About Hum", #selector(NSApplication.orderFrontStandardAboutPanel(_:))),
            .separator(),
            mi("Hide Hum", #selector(NSApplication.hide(_:)), "h"),
            mi("Quit Hum", #selector(NSApplication.terminate(_:)), "q"),
        ])
        sub("Edit", [
            mi("Cut", #selector(NSText.cut(_:)), "x"),
            mi("Copy", #selector(NSText.copy(_:)), "c"),
            mi("Paste", #selector(NSText.paste(_:)), "v"),
            mi("Select All", #selector(NSText.selectAll(_:)), "a"),
        ])
        sub("Controls", [
            mi("Play / Pause", #selector(menuToggle), "p", target: self),
            mi("Next", #selector(menuNext), arrowR, target: self),
            mi("Previous", #selector(menuPrevious), arrowL, target: self),
        ])
        sub("View", [
            mi("Toggle Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
        ])
        sub("Window", [
            mi("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            mi("Close", #selector(NSWindow.performClose(_:)), "w"),
        ])
        return main
    }

    // Menu bar glyph: the monkey. Eyes open while playing, asleep when paused.
    private static let iconPlaying = Monkey.template(playing: true)
    private static let iconPaused = Monkey.template(playing: false)

    @objc private func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.option) == true {
            player.toggle()
            return
        }
        if let p = popover, p.isShown { p.performClose(nil); return }
        showPopover()
    }

    private func showPopover() {
        player.refreshLists()
        let host = NSHostingController(rootView: PopoverView(p: player, art: art, openWindow: { [weak self] in self?.showWindow() }))
        host.sizingOptions = .preferredContentSize
        let p = NSPopover()
        p.behavior = .transient
        p.contentViewController = host
        p.delegate = self
        popover = p
        art.demand += 1
        if let b = item.button { p.show(relativeTo: b.bounds, of: b, preferredEdge: .minY) }
        NSApp.activate()
    }

    /// Debug: write a view (popover or window) to HUM_SNAPSHOT as a PNG.
    private func snapshot(_ view: NSView?) {
        guard let path = ProcessInfo.processInfo.environment["HUM_SNAPSHOT"], let v = view,
              let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(v.bounds.width * 2),
                                         pixelsHigh: Int(v.bounds.height * 2), bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = v.bounds.size  // 2x pixels for Retina-sharp screenshots
        v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }

    // Tear the SwiftUI tree down when closed so it uses no memory while hidden.
    func popoverDidClose(_ notification: Notification) {
        art.demand -= 1
        popover?.contentViewController = nil
        popover = nil
        // Hand freed pages back to the OS once the SwiftUI tree is gone.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { _ = malloc_zone_pressure_relief(nil, 0) }
    }
}

MainActor.assumeIsolated {
    if let dir = ProcessInfo.processInfo.environment["HUM_RENDER_ASSETS"] {
        Monkey.renderAssets(to: dir)
        exit(0)
    }
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
