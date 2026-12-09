import AppKit
import ServiceManagement
import SwiftUI

/// The Settings window (menu ❄︎ › Settings…, ⌘,). Snowfall has no Dock icon, so it
/// brings itself to the front when the window opens.
@MainActor
final class SettingsWindowController {
    private var window: NSWindow?
    let settings: AppSettings
    let location: LocationStore
    let loginItem = LoginItem()

    init(settings: AppSettings, location: LocationStore) {
        self.settings = settings
        self.location = location
    }

    func show() {
        loginItem.refresh()
        if window == nil {
            let host = NSHostingController(rootView: SettingsView(settings: settings, location: location, loginItem: loginItem))
            host.sizingOptions = [.preferredContentSize]
            let w = NSWindow(contentViewController: host)
            w.title = "Snowfall Settings"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @Bindable var settings: AppSettings
    var location: LocationStore
    @Bindable var loginItem: LoginItem

    private var v: Binding<SnowSettings> { $settings.values }

    /// The freezing speed on a log scale, so "twice as fast" and "half as fast" are equally far.
    private var iceSpeedLog: Binding<Double> {
        Binding(get: { log2(settings.values.iceSpeed) },
                set: { settings.values.iceSpeed = pow(2, ($0 * 4).rounded() / 4) })
    }

    private func helperBinding(_ h: Helper) -> Binding<Bool> {
        Binding(get: { settings.values.helpers.contains(h) },
                set: { on in
                    if on { settings.values.helpers.insert(h) } else { settings.values.helpers.remove(h) }
                })
    }

    private func hourLabel(_ h: Int) -> String { String(format: "%02d:00", h) }

    var body: some View {
        Form {
            Section("Snow") {
                Toggle(isOn: $settings.snowOn) {
                    Text("Snow")
                    Text("When off, the snow is hidden and Snowfall uses no CPU. Also in the menu: Turn Snow Off (⌘S), or Option-click ❄︎.")
                }
                Picker("Amount", selection: v.amount) {
                    ForEach(SnowAmount.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Shake snow off a window when it comes to the front", isOn: v.shakeOnFocus)
            }

            Section("Ice") {
                Toggle("Ice and icicles", isOn: v.iceEnabled)
                LabeledContent("Freezes") {
                    Slider(value: iceSpeedLog, in: -2...2) {
                        EmptyView()
                    } minimumValueLabel: {
                        Text("Slower")
                    } maximumValueLabel: {
                        Text("Faster")
                    }
                }
                .disabled(!settings.values.iceEnabled)
            }

            Section {
                Toggle(isOn: v.thaw) {
                    Text("Thaw during the day")
                    Text("Icicles drip and get shorter, and snowmen slowly melt. The snow on top stays.")
                }
                Toggle("Lighter snow by day, heavier at night", isOn: v.dayNightSnowfall)
                Picker("Daytime", selection: v.daytime) {
                    ForEach(DaytimeSource.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                if settings.values.daytime == .fixedHours {
                    Picker("Day starts", selection: v.dayStartHour) {
                        ForEach(0..<24, id: \.self) { Text(hourLabel($0)).tag($0) }
                    }
                    Picker("Day ends", selection: v.dayEndHour) {
                        ForEach((settings.values.dayStartHour + 1)...24, id: \.self) { Text(hourLabel($0)).tag($0) }
                    }
                } else {
                    sunStatus
                }
            } header: {
                Text("Day and night")
            }

            Section {
                Toggle("Come on their own when the ground snow gets deep", isOn: v.helpersComeOnTheirOwn)
                ForEach(Helper.allCases, id: \.self) { h in
                    Toggle(h.title, isOn: helperBinding(h))
                }
            } header: {
                Text("Snow helpers")
            } footer: {
                Text("Each visit is one of the checked helpers, picked at random. The snowman builder leaves a snowman behind.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Toggle(isOn: v.pauseOnBattery) {
                    Text("Pause on battery power")
                    Text("Snowfall always pauses in Low Power Mode.")
                }
                Toggle("Launch at login", isOn: $loginItem.enabled)
                if loginItem.status == .requiresApproval {
                    HStack {
                        Text("Needs your approval in Login Items.").foregroundStyle(.secondary)
                        Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                    }
                }
                if let error = loginItem.error {
                    Text(error).foregroundStyle(.red).font(.caption)
                }
            } header: {
                Text("Power and startup")
            }

            HStack {
                Spacer()
                Button("Restore Defaults") { settings.values = SnowSettings() }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 680)   // scrolls; fits a laptop screen
    }

    @ViewBuilder private var sunStatus: some View {
        switch location.status {
        case .found:
            if let c = location.coordinate {
                let day = sunDay(on: Date(), latitude: c.latitude, longitude: c.longitude, timeZone: .current)
                LabeledContent("Today") {
                    switch day {
                    case .window(let w): Text("Sunrise \(clock(w.start)), sunset \(clock(w.end))")
                    case .polarDay: Text("The sun doesn't set")
                    case .polarNight: Text("The sun doesn't rise")
                    }
                }
            }
        case .locating, .unknown:
            LabeledContent("Today") { Text("Finding your location…").foregroundStyle(.secondary) }
        case .denied, .failed:
            HStack {
                Text(location.status == .denied
                     ? "Location access is off, so fixed hours are used."
                     : "Couldn't find your location, so fixed hours are used.")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Try Again") { location.locate() }
            }
        }
    }

    private func clock(_ hours: Double) -> String {
        let minutes = Int((hours * 60).rounded()) % (24 * 60)
        return String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }
}
