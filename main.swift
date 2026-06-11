import AppKit
import ServiceManagement

// MARK: - Private API bridge
//
// macOS exposes "Natural scrolling" as a single global default,
// `com.apple.swipescrolldirection`. Writing the default alone does NOT take
// effect until logout. System Settings applies it live by calling the private
// `setSwipeScrollDirection(bool)` in PreferencePanesSupport.framework and then
// posting a distributed notification. We do the same, loaded via dlopen so we
// don't have to link the private framework at build time.

private typealias SetSwipeFn = @convention(c) (Bool) -> Void
private typealias GetSwipeFn = @convention(c) () -> Bool

final class ScrollToggle {
    static let shared = ScrollToggle()

    private var setFn: SetSwipeFn?
    private var getFn: GetSwipeFn?
    private let key = "com.apple.swipescrolldirection" as CFString

    private init() {
        let path = "/System/Library/PrivateFrameworks/PreferencePanesSupport.framework/PreferencePanesSupport"
        if let handle = dlopen(path, RTLD_NOW) {
            if let s = dlsym(handle, "setSwipeScrollDirection") {
                setFn = unsafeBitCast(s, to: SetSwipeFn.self)
            }
            if let g = dlsym(handle, "swipeScrollDirection") {
                getFn = unsafeBitCast(g, to: GetSwipeFn.self)
            }
        }
    }

    /// Whether natural ("content tracks finger") scrolling is currently on.
    var isNatural: Bool {
        if let getFn { return getFn() }
        return CFPreferencesGetAppBooleanValue(key, kCFPreferencesAnyApplication, nil)
    }

    /// Apply a new direction live and persist it to the global domain.
    func set(_ on: Bool) {
        setFn?(on)
        CFPreferencesSetValue(key,
                              (on ? kCFBooleanTrue : kCFBooleanFalse),
                              kCFPreferencesAnyApplication,
                              kCFPreferencesCurrentUser,
                              kCFPreferencesAnyHost)
        CFPreferencesSynchronize(kCFPreferencesAnyApplication,
                                 kCFPreferencesCurrentUser,
                                 kCFPreferencesAnyHost)
        DistributedNotificationCenter.default().postNotificationName(
            NSNotification.Name("SwipeScrollDirectionDidChangeNotification"),
            object: nil, userInfo: nil, deliverImmediately: true)
    }

    func toggle() { set(!isNatural) }

    /// True if the private setter was found (i.e. live toggling will work).
    var isAvailable: Bool { setFn != nil }
}

// MARK: - Menu bar app

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ note: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.action = #selector(handleClick(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        updateIcon()
        registerLoginItem()
    }

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let natural = ScrollToggle.shared.isNatural
        let symbol = natural ? "arrow.up.and.down.circle.fill" : "arrow.up.and.down.circle"
        let img = NSImage(systemSymbolName: symbol,
                          accessibilityDescription: "Natural scrolling \(natural ? "on" : "off")")
        img?.isTemplate = true
        button.image = img
        button.toolTip = "Natural scrolling: \(natural ? "ON" : "OFF")  (click to toggle)"
    }

    @objc private func handleClick(_ sender: Any?) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showMenu()
        } else {
            ScrollToggle.shared.toggle()
            updateIcon()
        }
    }

    // Right-click menu: state, launch-at-login toggle, quit.
    private func showMenu() {
        let menu = NSMenu()

        let natural = ScrollToggle.shared.isNatural
        let stateItem = NSMenuItem(title: "Natural Scrolling: \(natural ? "On" : "Off")",
                                   action: #selector(menuToggle), keyEquivalent: "")
        stateItem.target = self
        menu.addItem(stateItem)
        menu.addItem(.separator())

        let loginItem = NSMenuItem(title: "Launch at Login",
                                   action: #selector(toggleLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        menu.addItem(loginItem)
        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        // Show the menu for this click only, then detach so the next
        // left-click toggles directly again.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuToggle() {
        ScrollToggle.shared.toggle()
        updateIcon()
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("NaturalScrollToggle login item error: \(error)")
        }
    }

    @objc private func quit() { NSApp.terminate(nil) }

    private func registerLoginItem() {
        guard SMAppService.mainApp.status != .enabled else { return }
        do { try SMAppService.mainApp.register() }
        catch { NSLog("NaturalScrollToggle login item error: \(error)") }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
