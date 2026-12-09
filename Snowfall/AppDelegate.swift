import AppKit
import IOKit.ps

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation {
    let world = World()
    let settings = AppSettings()
    let location = LocationStore()
    lazy var settingsWindow = SettingsWindowController(settings: settings, location: location)
    var helperItem: NSMenuItem!
    /// Re-reads the time of day for the thaw and day/night snowfall.
    var dayTimer: Timer?
    var overlays: [NSWindow] = []
    var statusItem: NSStatusItem!
    var axItem: NSMenuItem!
    var lastTick = CACurrentMediaTime()
    let axQueue = DispatchQueue(label: "snowfall.ax", qos: .utility)
    var lastAXLog = ""
    var axBusy = false
    var axTick = 0

    /// Drives frames at the display's refresh rate (capped at 60 Hz); created per
    /// overlay rebuild on the first screen's view.
    var displayLink: CADisplayLink?
    var pollTimer: Timer?
    var axTimer: Timer?

    /// Reasons that come from notifications (screens asleep, locked, user switched away).
    /// The on/off switch, Low Power Mode and battery power are read when needed.
    var pauseReasons: Set<PauseReason> = []
    private(set) var runState = RunState.running
    var paused: Bool { runState.isStopped }
    var toggleItem: NSMenuItem!
    /// Says why the snow is paused; hidden while it runs or is turned off.
    var statusLine: NSMenuItem!
    var menu: NSMenu!
    
    /// User's choice for Dock & desktop-icon snow (only takes effect once permission is granted).
    var axEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "dockIconSnow") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "dockIconSnow") }
    }
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        settings.onChange = { [weak self] in self?.applySettings() }
        settings.onSnowOnChange = { [weak self] in self?.updatePaused() }
        runState = RunState(reasons: allPauseReasons)   // before the overlays, so they stay hidden if off
        location.onChange = { [weak self] in self?.updateDayCycle() }
        world.apply(settings.values)
        buildOverlays()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self else { return }
            let widgets = self.world.order.compactMap { self.world.piles[$0] }.map(\.frame)
            self.axQueue.async { AXScanner.writeDiagnostics(widgetWindows: widgets) }
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(buildOverlays),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let ws = NSWorkspace.shared.notificationCenter
        // Observers and timers below are delivered on the main queue / main run loop.
        ws.addObserver(forName: NSWorkspace.didHideApplicationNotification, object: nil, queue: .main) { [weak self] n in
            guard let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            let pid = Int(app.processIdentifier)
            MainActor.assumeIsolated { self?.world.recentlyHidden[pid] = CACurrentMediaTime() }
        }
        ws.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.world.lastSpaceChange = CACurrentMediaTime() }
        }
        observePauseReasons()
        
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "❄︎"
        // No `statusItem.menu`: the click handler opens the menu, or toggles the snow on Option-click.
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusItemClicked)
        statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        menu = NSMenu()
        menu.delegate = self
        toggleItem = NSMenuItem(title: "Turn Snow Off", action: #selector(toggleSnow), keyEquivalent: "s")
        toggleItem.target = self
        menu.addItem(toggleItem)
        statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        statusLine.target = self
        menu.addItem(statusLine)
        menu.addItem(.separator())
        let clear = NSMenuItem(title: "Clear Snow", action: #selector(clearSnow), keyEquivalent: "")
        clear.target = self
        axItem = NSMenuItem(title: "Snow on Dock & Desktop Icons", action: #selector(toggleAX), keyEquivalent: "")
        axItem.target = self
        helperItem = NSMenuItem(title: "Send a Helper", action: #selector(sendHelpers), keyEquivalent: "")
        helperItem.target = self
        let prefs = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        prefs.target = self
        menu.addItem(clear)
        menu.addItem(helperItem)
        menu.addItem(axItem)
        menu.addItem(.separator())
        menu.addItem(prefs)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Snowfall", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        
        // Ask for Accessibility once; afterwards it's available from the menu.
        if !AXIsProcessTrusted() && !UserDefaults.standard.bool(forKey: "askedAX") {
            UserDefaults.standard.set(true, forKey: "askedAX")
            requestAX()
        }
        
        statusItem.button?.appearsDisabled = runState == .off
        world.refreshSurfaces()
        if !paused { startPolling() }
        applySettings()
        #if DEBUG
        observeDebugCommands()
        #endif
    }

    #if DEBUG
    /// Debug builds only, for trying things out from Terminal:
    ///   send a helper: post "snowfall.debug.send" with the helper's name as the object
    ///   turn the snow off or on: post "snowfall.debug.toggle"
    ///   force the thaw: `defaults write <bundle id> debug.warmth -float 1` (0...1; delete to stop)
    func observeDebugCommands() {
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("snowfall.debug.send"), object: nil, queue: .main) { [weak self] n in
            let kind = (n.object as? String).flatMap(Helper.init)
            MainActor.assumeIsolated { self?.world.sendHelpers(only: kind) }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("snowfall.debug.toggle"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.toggleSnow() }
        }
        // Opens Settings and writes a picture of it to the file named by the object.
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("snowfall.debug.settings"), object: nil, queue: .main) { [weak self] n in
            guard let path = n.object as? String else { return }
            MainActor.assumeIsolated {
                self?.settingsWindow.show()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    guard let view = NSApp.windows.first(where: { $0.title == "Snowfall Settings" })?.contentView,
                          let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
                    view.cacheDisplay(in: view.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                }
            }
        }
        // Writes every character sprite, at 2x, as PNGs into the folder named by the object.
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("snowfall.debug.sprites"), object: nil, queue: .main) { n in
            guard let dir = n.object as? String else { return }
            MainActor.assumeIsolated {
                var sprites: [(String, CGImage)] = [("snowman", Sprites.snowman(scale: 2).image),
                                                    ("snowball", Sprites.snowball(scale: 2).image)]
                for kind in Helper.allCases {
                    for pose in 0..<3 { sprites.append(("\(kind.rawValue)-\(pose)", Sprites.helper(kind, pose: pose, scale: 2).image)) }
                }
                sprites.append(("drop", Sprites.drop(r: 1.2, scale: 2).image))
                for (name, image) in sprites {
                    let rep = NSBitmapImageRep(cgImage: image)
                    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
                }
            }
        }
    }
    #endif

    // MARK: Settings

    /// Takes on changed settings (called once per change, not per frame).
    func applySettings() {
        world.apply(settings.values)
        if settings.values.daytime == .sun && (settings.values.thaw || settings.values.dayNightSnowfall) {
            location.refreshIfStale()
        }
        updateDayCycle()
        updatePaused()
    }

    /// Daytime today: the fixed hours, or sunrise to sunset where the Mac is
    /// (fixed hours until the location is known).
    func daytimeWindow(now: Date) -> DayWindow? {
        let s = settings.values
        if s.daytime == .sun, let c = location.coordinate {
            return sunDay(on: now, latitude: c.latitude, longitude: c.longitude, timeZone: .current).daytime
        }
        return DayWindow(start: Double(s.dayStartHour), end: Double(s.dayEndHour))
    }

    /// How warm it is and how hard it snows at this time of day (every 30 s).
    func updateDayCycle() {
        let s = settings.values
        let now = Date()
        let window = daytimeWindow(now: now)
        let hour = localHour(of: now, in: .current)
        world.thawRate = s.thaw ? peakThawRate * CGFloat(warmth(atHour: hour, window: window)) : 0
        #if DEBUG
        if let w = UserDefaults.standard.object(forKey: "debug.warmth") as? Double { world.thawRate = peakThawRate * CGFloat(w) }
        #endif
        world.snowfallFactor = s.dayNightSnowfall ? snowfallFactor(daylight: daylight(atHour: hour, window: window)) : 1
    }

    @objc func showSettings() { settingsWindow.show() }

    // MARK: Pausing

    /// Pause while nobody can see the snow (screens asleep, screen locked, user switched
    /// away) and in Low Power Mode. The snow stays where it is.
    func observePauseReasons() {
        let ws = NSWorkspace.shared.notificationCenter
        let dnc = DistributedNotificationCenter.default()
        let events: [(NotificationCenter, Notification.Name, PauseReason, Bool)] = [
            (ws, NSWorkspace.screensDidSleepNotification, .screensAsleep, true),
            (ws, NSWorkspace.screensDidWakeNotification, .screensAsleep, false),
            (ws, NSWorkspace.sessionDidResignActiveNotification, .sessionInactive, true),
            (ws, NSWorkspace.sessionDidBecomeActiveNotification, .sessionInactive, false),
            (dnc, Notification.Name("com.apple.screenIsLocked"), .screenLocked, true),
            (dnc, Notification.Name("com.apple.screenIsUnlocked"), .screenLocked, false),
        ]
        for (center, name, reason, active) in events {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if active { self.pauseReasons.insert(reason) } else { self.pauseReasons.remove(reason) }
                    self.updatePaused()
                }
            }
        }
        NotificationCenter.default.addObserver(
            forName: Notification.Name.NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updatePaused() }
        }
        // Plugged in or unplugged. The source is on the main run loop, so the callback runs there.
        if let source = IOPSNotificationCreateRunLoopSource({ _ in
            MainActor.assumeIsolated { (NSApp.delegate as? AppDelegate)?.updatePaused() }
        }, nil)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }
    }

    /// Running on battery power (false on a desktop Mac, or when it can't tell).
    var onBattery: Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return false }
        return (type as String) == kIOPMBatteryPowerKey
    }

    /// Every current reason to stop the snow, including the user's on/off switch.
    var allPauseReasons: Set<PauseReason> {
        var reasons = pauseReasons
        if !settings.snowOn { reasons.insert(.turnedOff) }
        if ProcessInfo.processInfo.isLowPowerModeEnabled { reasons.insert(.lowPower) }
        if settings.values.pauseOnBattery && onBattery { reasons.insert(.battery) }
        return reasons
    }

    /// Starts, pauses or turns off the snow to match the pause reasons. While the
    /// snow is turned off, no other reason going away can start it again.
    func updatePaused() {
        let reasons = allPauseReasons
        let state = RunState(reasons: reasons)
        guard state != runState else { return }
        let old = runState
        runState = state
        NSLog("%@", "Snowfall \(state) \(reasons.map(\.rawValue).sorted())")
        statusItem?.button?.appearsDisabled = state == .off   // a dimmed ❄︎ while off

        if state == .off {
            overlays.forEach { $0.orderOut(nil) }
        } else if old == .off {
            overlays.forEach { $0.orderFrontRegardless() }
            // Turned on while something else keeps it paused: show the snow that's there.
            if state == .paused { for w in overlays { (w.contentView as? SnowView)?.render() } }
        }
        if state.isStopped {
            displayLink?.isPaused = true
            pollTimer?.invalidate(); pollTimer = nil
            axTimer?.invalidate(); axTimer = nil
            dayTimer?.invalidate(); dayTimer = nil
        } else {
            // The snow stays where it was; piles on windows that moved meanwhile fall off.
            lastTick = CACurrentMediaTime()   // no jump in dt after the pause
            world.refreshSurfaces()
            updateDayCycle()
            startPolling()
            displayLink?.isPaused = false
        }
    }

    /// Option-click on ❄︎ turns the snow off or on; any other click opens the menu.
    @objc func statusItemClicked() {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .leftMouseDown && event.modifierFlags.contains(.option) {
            toggleSnow()
            return
        }
        statusItem.menu = menu
        statusItem.button?.performClick(nil)   // opens the menu, and returns when it closes
        statusItem.menu = nil
    }

    @objc func toggleSnow() { settings.snowOn.toggle() }

    /// Window list polling 5x/s (snow reacts to a moved window within 0.2 s), and
    /// Accessibility polling 10x/s.
    func startPolling() {
        guard pollTimer == nil else { return }
        let poll = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.world.refreshSurfaces() }
        }
        let ax = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.scanAX() }
        }
        // The time of day, for the thaw and day/night snowfall.
        let day = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateDayCycle() }
        }
        day.tolerance = 5
        for t in [poll, ax, day] { RunLoop.main.add(t, forMode: .common) }
        pollTimer = poll
        axTimer = ax
        dayTimer = day
    }
    
    /// Dock every tick (10x/s, so magnification reacts quickly); desktop icons and
    /// widget cards every 5th tick. Skips a tick if the previous scan is still running.
    func scanAX() {
        guard !axBusy else { return }
        axBusy = true
        axTick += 1
        let enabled = axEnabled, full = axTick % 5 == 1
        axQueue.async { [weak self] in
            let dock = AXScanner.scanDock(enabled: enabled)
            let icons = full ? AXScanner.scanIcons(enabled: enabled) : nil
            let cards = full ? AXScanner.widgetCards() : nil   // shape refinement only, not gated by the switch
            DispatchQueue.main.async {
                guard let self else { return }
                self.axBusy = false
                if let cards { self.world.widgetCards = cards }
                guard self.axEnabled == enabled else { return }   // toggled meanwhile
                self.world.updateDockItems(dock.items)
                self.world.axSurfaces = (dock.surfaces, icons ?? self.world.axSurfaces.icons)
                let result = self.world.axSurfaces
                // Log changes: `log stream --predicate 'process == "Snowfall"'`
                let msg = "AX enabled=\(enabled) trusted=\(AXIsProcessTrusted()) dock=\(result.dock.count) icons=\(result.icons.count)"
                if msg != self.lastAXLog { NSLog("%@", msg); self.lastAXLog = msg }
            }
        }
    }
    
    func menuWillOpen(_ menu: NSMenu) {
        let trusted = AXIsProcessTrusted()
        axItem.state = axEnabled && trusted ? .on : .off
        axItem.title = trusted ? "Snow on Dock & Desktop Icons"
        : "Snow on Dock & Desktop Icons (needs Accessibility)…"
        let helpers = settings.values.helpers
        helperItem.title = helpers == [.elf] || helpers.isEmpty ? "Send the Elf" : "Send a Helper"
        toggleItem.title = settings.snowOn ? "Turn Snow Off" : "Turn Snow On"
        let reasons = allPauseReasons
        let status = pauseStatus(reasons: reasons)
        statusLine.isHidden = status == nil
        statusLine.title = status ?? ""
        // Pausing on battery is a setting, so that line opens Settings; the others are greyed out.
        statusLine.action = reasons.contains(.battery) ? #selector(showSettings) : nil
    }

    /// While the snow is off there's nothing for a helper to clear, or for Clear Snow to clear visibly.
    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(sendHelpers) || item.action == #selector(clearSnow) { return settings.snowOn }
        return true
    }
    
    /// With permission: a plain on/off switch. Without: ask for permission.
    @objc func toggleAX() {
        if AXIsProcessTrusted() {
            axEnabled.toggle()
            if !axEnabled { world.shakeOffAXSurfaces() }
        } else {
            axEnabled = true
            requestAX()
        }
    }
    
    func requestAX() {
        let key = "AXTrustedCheckOptionPrompt"   // kAXTrustedCheckOptionPrompt, a global var Swift 6 won't read
        if !AXIsProcessTrustedWithOptions([key: true] as CFDictionary) {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        }
    }
    
    @objc func buildOverlays() {
        displayLink?.invalidate()
        displayLink = nil
        overlays.forEach { $0.orderOut(nil) }
        overlays.removeAll()
        guard let primary = NSScreen.screens.first?.frame else { return }
        
        var desktop = CGRect.null
        var screens: [CGRect] = []
        for screen in NSScreen.screens {
            let f = screen.frame
            // Convert AppKit (bottom-left) to global top-left coords.
            let origin = CGPoint(x: f.minX, y: primary.maxY - f.maxY)
            desktop = desktop.union(CGRect(origin: origin, size: f.size))
            screens.append(CGRect(origin: origin, size: f.size))
            
            let w = NSWindow(contentRect: f, styleMask: .borderless, backing: .buffered, defer: false)
            w.setFrame(f, display: false)
            w.isOpaque = false
            w.backgroundColor = .clear
            w.hasShadow = false
            w.ignoresMouseEvents = true
            w.level = .statusBar
            w.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
            w.contentView = SnowView(world: world, frame: NSRect(origin: .zero, size: f.size), origin: origin,
                                     scale: screen.backingScaleFactor)
            if runState != .off { w.orderFrontRegardless() }
            overlays.append(w)
        }
        world.desktop = desktop
        world.screens = screens
        if let space = (NSScreen.main ?? NSScreen.screens.first)?.colorSpace?.cgColorSpace,
           space.model == .rgb, space !== renderColorSpace {
            renderColorSpace = space
            Sprites.clearCache()   // redrawn in the new space
        }

        // One frame clock for all screens, from the first screen's display.
        if let view = overlays.first?.contentView {
            let link = view.displayLink(target: self, selector: #selector(step(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
            link.isPaused = paused
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
        // Paused, the new views would stay empty until the snow resumes: draw what's there once.
        if runState == .paused {
            for w in overlays { (w.contentView as? SnowView)?.render() }
        }
    }

    @objc func step(_ link: CADisplayLink) { tick() }
    
    func tick() {
        let now = CACurrentMediaTime()
        let dt = min(now - lastTick, 0.05)
        lastTick = now
        world.update(dt: CGFloat(dt))
        for w in overlays { (w.contentView as? SnowView)?.render() }
    }
    
    @objc func clearSnow() { world.clearSnow() }
    @objc func sendHelpers() { world.sendHelpers() }
}
