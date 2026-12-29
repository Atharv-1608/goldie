import AppKit
import GoldieCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let sizes: [(name: String, scale: Double)] = [("Small", 0.16), ("Medium", 0.24), ("Large", 0.34)]

    private let defaults = UserDefaults.standard
    private var panel: NSPanel!
    private var view: DogView!
    private var brain: DogBrain!
    private var statusItem: NSStatusItem!
    private let bubble = Bubble()
    private var welcome: WelcomeWindow?

    private var animationTimer: Timer?
    /// Shows the speech bubble of a reminder, once the dog sits.
    private var speak: (() -> Void)?
    private var lastFrame = CACurrentMediaTime()
    private var checkTimer: Timer?
    private var lastCheck = CACurrentMediaTime()

    private var reminders: ReminderClock!
    private var screenIsOff = false
    /// Goes up with every visit, so an old countdown can't end a newer visit.
    private var visitNumber = 0
    private var isVisiting = false

    private var scale: Double { defaults.double(forKey: "scale") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["scale": 0.24, "sleepMinutes": 5,
                                     "waterMinutes": 45, "breakMinutes": 45, "isOn": true])
        guard let files = dogPictureFiles() else {
            let alert = NSAlert()
            alert.messageText = "Goldie's pictures are missing"
            alert.informativeText = "Build the app again with build.sh, then open Goldie.app."
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        view = DogView(files: files, scale: scale)
        panel = NSPanel(contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.contentView = view
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        // Clicks go to whatever is behind the dog.
        panel.ignoresMouseEvents = true
        placeOnDesktop()

        let area = walkingArea
        brain = DogBrain(x: (area.lowerBound + area.upperBound) / 2, bounds: area, stride: Double(DogView.stride) * scale,
                         frontOffset: Double(DogView.frontOffset) * scale)
        reminders = ReminderClock(water: 0, rest: 0)
        applySettings()

        setUpMenu()
        observeSystem()
        drawFrame()
        startChecking()
        if defaults.bool(forKey: "welcomed") {
            setOn(defaults.bool(forKey: "isOn"))
        } else {
            showWelcome()
        }
    }

    private func applySettings() {
        brain.sleepAfter = Double(defaults.integer(forKey: "sleepMinutes")) * 60
        reminders.water = Double(defaults.integer(forKey: "waterMinutes")) * 60
        reminders.rest = Double(defaults.integer(forKey: "breakMinutes")) * 60
    }

    private func observeSystem() {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(screenChanged),
                           name: NSApplication.didChangeScreenParametersNotification, object: nil)
        center.addObserver(self, selector: #selector(updateAnimation),
                           name: NSWindow.didChangeOcclusionStateNotification, object: panel)
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(self, selector: #selector(screenWentOff), name: name, object: nil)
        }
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(screenCameOn), name: name, object: nil)
        }
    }

    @objc private func screenWentOff() {
        screenIsOff = true
        checkTimer?.invalidate()
        updateAnimation()
    }

    @objc private func screenCameOn() {
        screenIsOff = false
        startChecking()
        updateAnimation()
    }

    // MARK: - Moving

    private var screenArea: CGRect { NSScreen.screens.first?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1280, height: 800) }

    private var walkingArea: ClosedRange<Double> {
        let area = screenArea, half = Double(DogView.canvas.width) * scale / 2
        let low = Double(area.minX) + half
        return low...max(low, Double(area.maxX) - half)
    }

    /// The dog is asleep and fully drawn, so the picture doesn't change.
    private var isResting: Bool { brain.activity == .sleeping }

    private var frameInterval: Double {
        // Asleep, one look a second is enough to notice that the user is back.
        if isResting { return 1 }
        // One look for each picture.
        let interval = 1 / brain.pictureRate
        if #available(macOS 12, *), ProcessInfo.processInfo.isLowPowerModeEnabled { return interval * 2 }
        return interval
    }

    /// Runs only while the dog can be seen, and only as often as the picture needs.
    @objc private func updateAnimation() {
        let isSeen = panel.isVisible && !screenIsOff && (isVisiting || panel.occlusionState.contains(.visible))
        guard isSeen else {
            animationTimer?.invalidate()
            animationTimer = nil
            return
        }
        let interval = frameInterval
        if let timer = animationTimer, timer.timeInterval == interval { return }
        if animationTimer == nil { lastFrame = CACurrentMediaTime() }
        animationTimer?.invalidate()
        let timer = Timer(timeInterval: interval, target: self, selector: #selector(animate), userInfo: nil, repeats: true)
        timer.tolerance = interval * (interval >= 1 ? 0.5 : 0.15)
        RunLoop.main.add(timer, forMode: .common)
        animationTimer = timer
    }

    @objc private func animate() {
        drawFrame()
        updateAnimation()
    }

    private func drawFrame() {
        let now = CACurrentMediaTime()
        // After the Mac sleeps, carry on instead of catching up.
        let dt = min(now - lastFrame, 0.25)
        lastFrame = now
        let wasResting = isResting
        brain.update(dt: dt, idleSeconds: secondsSinceInput())
        // Skipped only once the dog has been drawn asleep.
        if !(wasResting && isResting) { view.update(brain: brain) }
        let origin = CGPoint(x: CGFloat(brain.x) - view.frame.width / 2, y: screenArea.minY)
        if panel.frame.origin != origin { panel.setFrameOrigin(origin) }
        if brain.activity == .sitting, let speak = speak {
            self.speak = nil
            speak()
        }
    }

    private func secondsSinceInput() -> Double {
        // kCGAnyInputEventType has no Swift name. This gives a time only, never what was typed.
        guard let any = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: any)
    }

    @objc private func screenChanged() { brain.setBounds(walkingArea) }

    // MARK: - Visits: the only times the dog comes in front of other apps

    private func placeOnDesktop() {
        // Above the desktop icons and below every app window.
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    }

    /// Brings the dog to the front with a speech bubble for up to 20 seconds.
    private func remind(_ reminder: Reminder) {
        visitNumber += 1
        let number = visitNumber
        isVisiting = true
        brain.hold()
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.orderFrontRegardless()
        updateAnimation()

        let title: String, detail: String
        switch reminder {
        case .water: (title, detail) = ("Water time!", "Take a few sips.")
        case .rest: (title, detail) = ("Break time!", "Stand up and stretch.")
        case .both: (title, detail) = ("Break time!", "Stretch, and drink some water.")
        }
        // The dog may still be walking. It speaks once it sits.
        speak = { [weak self] in
            guard let self = self else { return }
            let top = self.screenArea.minY + self.view.frame.height * 0.95
            self.bubble.show(title, detail, prop: reminder == .water ? .glass : .treat,
                             at: CGPoint(x: CGFloat(self.brain.frontX), y: top), in: self.screenArea) { [weak self] in self?.endVisit() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in
                if self?.visitNumber == number { self?.endVisit() }
            }
        }
    }

    private func endVisit() {
        guard isVisiting else { return }
        visitNumber += 1
        isVisiting = false
        speak = nil
        bubble.hide()
        brain.release()
        placeOnDesktop()
        if panel.isVisible { panel.orderFrontRegardless() }
        updateAnimation()
    }

    private func startChecking() {
        checkTimer?.invalidate()
        lastCheck = CACurrentMediaTime()
        let timer = Timer(timeInterval: 10, target: self, selector: #selector(check), userInfo: nil, repeats: true)
        timer.tolerance = 2
        RunLoop.main.add(timer, forMode: .common)
        checkTimer = timer
    }

    @objc private func check() {
        let now = CACurrentMediaTime()
        let dt = min(now - lastCheck, 20)
        lastCheck = now
        updateAnimation()
        guard panel.isVisible else { return }
        let idle = secondsSinceInput()
        reminders.update(dt: dt, idleSeconds: idle)
        if !isVisiting, idle < 60, let reminder = reminders.takeDue() { remind(reminder) }
    }

    // MARK: - Menu

    private func setUpMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "Goldie")
        icon?.isTemplate = true
        statusItem.button?.image = icon
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let header = NSMenuItem()
        header.view = switchRow()
        menu.addItem(header)
        menu.addItem(.separator())
        if panel.isVisible {
            add(menu, brain.isNapping ? "Wake Up" : "Take a Nap", #selector(toggleNap))
            menu.addItem(.separator())
        }

        addChoices(menu, "Water Reminder", "waterMinutes", reminderMinutes, custom: true)
        addChoices(menu, "Break Reminder", "breakMinutes", reminderMinutes, custom: true)
        if panel.isVisible { add(menu, "Show a Reminder Now", #selector(tryReminder)) }
        menu.addItem(.separator())

        let sizeMenu = NSMenu()
        for (index, size) in Self.sizes.enumerated() {
            let item = add(sizeMenu, size.name, #selector(chooseSize(_:)))
            item.tag = index
            item.state = abs(size.scale - scale) < 0.001 ? .on : .off
        }
        addSubmenu(menu, "Size", sizeMenu)
        addChoices(menu, "Sleep When Idle For", "sleepMinutes", [1, 2, 5, 10], custom: true)
        add(menu, "About Goldie…", #selector(showWelcome))
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Goldie", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    /// "Goldie" with an on/off switch, at the top of the menu.
    private func switchRow() -> NSView {
        let row = NSView(frame: CGRect(x: 0, y: 0, width: 240, height: 34))
        row.autoresizingMask = .width
        let label = NSTextField(labelWithString: "Goldie")
        label.font = .boldSystemFont(ofSize: 14)
        let toggle = NSSwitch()
        toggle.state = panel.isVisible ? .on : .off
        toggle.target = self
        toggle.action = #selector(switched(_:))
        toggle.setAccessibilityLabel("Goldie on or off")
        for item in [label, toggle] {
            item.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(item)
            item.centerYAnchor.constraint(equalTo: row.centerYAnchor).isActive = true
        }
        label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14).isActive = true
        toggle.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14).isActive = true
        return row
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    private func addSubmenu(_ menu: NSMenu, _ title: String, _ submenu: NSMenu) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        menu.addItem(item)
    }

    /// A submenu that saves a number of minutes under `key`. 0 means off.
    private func addChoices(_ menu: NSMenu, _ title: String, _ key: String, _ minutes: [Int], custom: Bool = false) {
        let submenu = NSMenu()
        let chosen = defaults.integer(forKey: key)
        for value in Set(minutes + [chosen]).sorted() {
            let item = add(submenu, minutesName(value), #selector(chooseMinutes(_:)))
            item.tag = value
            item.representedObject = key
            item.state = value == chosen ? .on : .off
        }
        if custom {
            submenu.addItem(.separator())
            let item = add(submenu, "Other…", #selector(typeMinutes(_:)))
            item.representedObject = key
        }
        addSubmenu(menu, title, submenu)
    }

    @objc private func chooseMinutes(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        setMinutes(sender.tag, key)
    }

    private func setMinutes(_ minutes: Int, _ key: String) {
        defaults.set(minutes, forKey: key)
        applySettings()
        if key != "sleepMinutes" { reminders.restart() }
    }

    @objc private func typeMinutes(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String else { return }
        let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 80, height: 24))
        field.integerValue = max(1, defaults.integer(forKey: key))
        let alert = NSAlert()
        switch key {
        case "waterMinutes": alert.messageText = "Minutes between water reminders"
        case "breakMinutes": alert.messageText = "Minutes between break reminders"
        default: alert.messageText = "Minutes without activity before Goldie sleeps"
        }
        alert.informativeText = "Enter a number from 1 to 480."
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn,
              let minutes = Int(field.stringValue.trimmingCharacters(in: .whitespaces)) else { return }
        setMinutes(min(max(minutes, 1), 480), key)
    }

    @objc private func toggleNap() {
        brain.isNapping ? brain.wake() : brain.nap()
        updateAnimation()
    }

    @objc private func switched(_ sender: NSSwitch) { setOn(sender.state == .on) }

    /// Off means off: no dog and no reminders. The choice is remembered.
    private func setOn(_ on: Bool) {
        defaults.set(on, forKey: "isOn")
        statusItem.button?.appearsDisabled = !on
        if on {
            panel.orderFrontRegardless()
        } else {
            endVisit()
            panel.orderOut(nil)
        }
        updateAnimation()
    }

    @objc private func tryReminder() {
        if panel.isVisible { remind(.water) }
    }

    @objc private func chooseSize(_ sender: NSMenuItem) {
        endVisit()
        defaults.set(Self.sizes[sender.tag].scale, forKey: "scale")
        view.setScale(scale)
        panel.setContentSize(view.frame.size)
        brain.stride = Double(DogView.stride) * scale
        brain.frontOffset = Double(DogView.frontOffset) * scale
        brain.setBounds(walkingArea)
        view.update(brain: brain)
        drawFrame()
    }

    // MARK: - Welcome

    /// Shown on first launch, before the dog appears, and again from the menu.
    @objc private func showWelcome() {
        guard welcome == nil else {
            welcome?.bringToFront()
            return
        }
        welcome = WelcomeWindow(water: defaults.integer(forKey: "waterMinutes"),
                                rest: defaults.integer(forKey: "breakMinutes")) { [weak self] answer in
            guard let self = self else { return }
            self.welcome = nil
            let isFirstTime = !self.defaults.bool(forKey: "welcomed")
            self.defaults.set(true, forKey: "welcomed")
            if let choices = answer {
                self.setMinutes(choices.water, "waterMinutes")
                self.setMinutes(choices.rest, "breakMinutes")
            }
            // "Not Now" later on changes nothing.
            if answer != nil || isFirstTime { self.setOn(answer != nil) }
        }
        welcome?.bringToFront()
    }
}

/// The offered times. 0 is off.
let reminderMinutes = [0, 15, 30, 45, 60, 90, 120]

/// "Off", "1 Minute" or "45 Minutes".
func minutesName(_ minutes: Int) -> String {
    minutes == 0 ? "Off" : minutes == 1 ? "1 Minute" : "\(minutes) Minutes"
}

func loadImage(_ url: URL) -> CGImage? {
    CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
}

/// Every picture of the dog by name, or nil if one is missing.
func dogPictureFiles() -> [String: URL]? {
    var files: [String: URL] = [:]
    for name in dogPictures.values.joined() {
        guard let file = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "dog") else { return nil }
        files[name] = file
    }
    return files
}
