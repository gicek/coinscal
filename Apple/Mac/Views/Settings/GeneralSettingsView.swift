import SwiftUI

/// General pane: app behavior, prices, and updates. Menu bar and desktop options live in `DisplaySettingsView`.
struct GeneralSettingsView: View {
    @EnvironmentObject var settingsVM: SettingsViewModel
    @EnvironmentObject var updateController: UpdateController

    var body: some View {
        Form {
            Section {
                Toggle(loc("general.launch.atLogin"), isOn: Binding(
                    get: { settingsVM.settings.launchAtLogin },
                    set: { newVal in
                        settingsVM.settings.launchAtLogin = newVal
                        LaunchAtLoginService.shared.setEnabled(newVal)
                    }
                ))

                SettingsPickerRow(loc("general.language.label")) {
                    Picker(loc("general.language.label"), selection: $settingsVM.settings.language) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                }
            }

            // Applies to the menu bar, panel, desktop ticker, widgets, and alerts.
            Section(loc("general.section.prices")) {
                SettingsPickerRow(loc("general.display.currency")) {
                    Picker(loc("general.display.currency"), selection: $settingsVM.settings.baseCurrency) {
                        ForEach(BaseCurrency.allCases) { currency in
                            Text(currency.displayName).tag(currency)
                        }
                    }
                }

                SettingsPickerRow(loc("general.display.priceChangeBasis")) {
                    Picker(loc("general.display.priceChangeBasis"), selection: $settingsVM.settings.priceChangeBasis) {
                        ForEach(PriceChangeBasis.allCases, id: \.self) { basis in
                            Text(loc(basis.titleKey)).tag(basis)
                        }
                    }
                    .id(settingsVM.settings.language)
                }
            }

            alertsSection

            Section(loc("general.section.updates")) {
                Toggle(loc("general.updates.automatic"), isOn: Binding(
                    get: { updateController.automaticallyChecksForUpdates },
                    set: { updateController.setAutomaticallyChecksForUpdates($0) }
                ))
                .disabled(!updateController.isAvailable)

                Toggle(loc("general.updates.autoInstall"), isOn: Binding(
                    get: { updateController.automaticallyInstallsUpdates },
                    set: { updateController.setAutomaticallyInstallsUpdates($0) }
                ))
                .disabled(!updateController.canAutomaticallyInstallUpdates)

                HStack {
                    Text(String(format: loc("about.version"), Constants.appVersion))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    Spacer()
                    Button(loc("menu.checkForUpdates")) {
                        updateController.checkForUpdates()
                    }
                    .disabled(!updateController.canCheckForUpdates)
                }
            }
        }
        .formStyle(.grouped)
    }
}

extension GeneralSettingsView {
    /// The master switch for price alerts and how they look; each coin's condition is set in the Watchlist pane.
    private var alertsSection: some View {
        Section(loc("general.notification.priceAlert")) {
            Toggle(loc("alerts.enabled"), isOn: $settingsVM.settings.priceChangeNotificationEnabled)

            Group {
                SettingsPickerRow(loc("alerts.style")) {
                    Picker(loc("alerts.style"), selection: $settingsVM.settings.alertStyle) {
                        ForEach(AlertStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    .id(settingsVM.settings.language)
                }

                Group {
                    SettingsPickerRow(loc("alerts.displays")) {
                        Picker(loc("alerts.displays"), selection: $settingsVM.settings.notchAlertDisplays) {
                            ForEach(NotchAlertDisplays.allCases) { displays in
                                Text(displays.displayName).tag(displays)
                            }
                        }
                        .id(settingsVM.settings.language)
                    }

                    Toggle(loc("alerts.sound"), isOn: $settingsVM.settings.notchAlertSound)
                }
                .disabled(settingsVM.settings.alertStyle != .notch)

                HStack(alignment: .firstTextBaseline) {
                    if settingsVM.settings.alertStyle == .notch {
                        Text(loc("alerts.notch.note"))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button(loc("alerts.preview")) {
                        NotificationCenter.default.post(name: .coinscalPreviewPriceAlert, object: nil)
                    }
                }
            }
            .disabled(!settingsVM.settings.priceChangeNotificationEnabled)
        }
    }
}

/// A form row with a label on the left and a menu picker of fixed width on the right.
struct SettingsPickerRow<Content: View>: View {
    private let label: String
    private let width: CGFloat
    private let content: Content

    init(_ label: String, width: CGFloat = 220, @ViewBuilder content: () -> Content) {
        self.label = label
        self.width = width
        self.content = content()
    }

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            content
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: width, alignment: .trailing)
        }
    }
}
