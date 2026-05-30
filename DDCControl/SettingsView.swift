import SwiftUI

// MARK: - Settings Window

struct SettingsView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        TabView {
            GeneralTab()
                .tabItem { Label("Generali", systemImage: "gearshape") }
            AdvancedTab()
                .tabItem { Label("Avanzate", systemImage: "slider.horizontal.3") }
            LogTab()
                .tabItem { Label("Log", systemImage: "terminal") }
        }
        .frame(minWidth: 480, minHeight: 360)
    }
}

// MARK: - General Tab

struct GeneralTab: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        Form {
            Section("Controllo manuale") {
                LabeledContent {
                    HStack(spacing: 8) {
                        Slider(value: $state.settingsBrightness,
                               in: state.minBrightness...state.maxBrightness)
                            .onChange(of: appState.settingsBrightness) { _, v in
                                appState.snapSettingsBrightness(to: v)
                            }
                        Text("\(Int(appState.settingsBrightness))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .trailing)
                    }
                } label: {
                    Label("Luminosità", systemImage: "sun.max")
                }

                LabeledContent {
                    HStack(spacing: 8) {
                        Slider(value: $state.settingsContrast,
                               in: state.minContrast...state.maxContrast)
                            .onChange(of: appState.settingsContrast) { _, v in
                                appState.snapSettingsContrast(to: v)
                            }
                        Text("\(Int(appState.settingsContrast))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .trailing)
                    }
                } label: {
                    Label("Contrasto", systemImage: "circle.lefthalf.filled")
                }
            }

            Section {
                LabeledContent("L min") {
                    HStack(spacing: 8) {
                        Slider(value: $state.minBrightness, in: 0...state.maxBrightness)
                            .onChange(of: appState.minBrightness) { _, v in
                                appState.snapMinBrightness(to: v)
                            }
                        Text("\(Int(appState.minBrightness))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .trailing)
                    }
                }

                LabeledContent("L max") {
                    HStack(spacing: 8) {
                        Slider(value: $state.maxBrightness, in: state.minBrightness...100)
                            .onChange(of: appState.maxBrightness) { _, v in
                                appState.snapMaxBrightness(to: v)
                            }
                        Text("\(Int(appState.maxBrightness))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .trailing)
                    }
                }

                LabeledContent("C min") {
                    HStack(spacing: 8) {
                        Slider(value: $state.minContrast, in: 0...state.maxContrast)
                            .onChange(of: appState.minContrast) { _, v in
                                appState.snapMinContrast(to: v)
                            }
                        Text("\(Int(appState.minContrast))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .trailing)
                    }
                }

                LabeledContent("C max") {
                    HStack(spacing: 8) {
                        Slider(value: $state.maxContrast, in: state.minContrast...100)
                            .onChange(of: appState.maxContrast) { _, v in
                                appState.snapMaxContrast(to: v)
                            }
                        Text("\(Int(appState.maxContrast))")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .trailing)
                    }
                }
            } header: {
                Text("Limiti slider principale")
            } footer: {
                Text("Lo slider principale (0–100) viene mappato su questi valori per luminanza e contrasto.")
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Advanced Tab

struct AdvancedTab: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState

        Form {
            Section("Target display") {
                TextField("Opzionale: 1 oppure uuid:…", text: $state.customDisplayTarget)

                Text("Se vuoto, usa il display selezionato nel pannello principale.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Set") {
                Picker("Parametro", selection: $state.advancedSetControl) {
                    ForEach(AppState.ScalarControl.allCases) { c in
                        Text(c.title).tag(c)
                    }
                }
                .onChange(of: appState.advancedSetControl) { _, c in
                    appState.handleAdvancedSetControlChange(c)
                }

                HStack(spacing: 8) {
                    Slider(value: $state.advancedSetValue, in: 0...100)
                        .onChange(of: appState.advancedSetValue) { _, v in
                            appState.snapAdvancedSetValue(to: v)
                        }
                    Text("\(Int(appState.advancedSetValue))")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 28, alignment: .trailing)
                    Button("Esegui") {
                        appState.runAdvancedSetCommand()
                    }
                }
            }

            Section("Input / Mute / PBP") {
                Toggle("Usa input-alt", isOn: $state.advancedUseAltInput)
                    .onChange(of: appState.advancedUseAltInput) { _, _ in
                        appState.handleAdvancedInputToggle()
                    }

                HStack {
                    Picker("Input", selection: $state.advancedInputValue) {
                        ForEach(appState.advancedUseAltInput
                                ? appState.inputAltOptions
                                : appState.inputOptions) { o in
                            Text("\(o.label) (\(o.value))").tag(o.value)
                        }
                    }
                    Button("Imposta") {
                        let key = appState.advancedUseAltInput ? "input-alt" : "input"
                        appState.runAdvancedDisplayCommand(["set", key,
                                                            "\(appState.advancedInputValue)"])
                    }
                }

                HStack {
                    Picker("Mute", selection: $state.advancedMuteValue) {
                        Text("On").tag("on")
                        Text("Off").tag("off")
                    }
                    .pickerStyle(.segmented)
                    Button("Applica") {
                        appState.runAdvancedDisplayCommand(["set", "mute",
                                                            appState.advancedMuteValue])
                    }
                }

                HStack {
                    Picker("PBP", selection: $state.advancedPBPValue) {
                        ForEach(appState.pbpOptions) { o in
                            Text("\(o.label) (\(o.value))").tag(o.value)
                        }
                    }
                    Button("Applica") {
                        appState.runAdvancedDisplayCommand(["set", "pbp",
                                                            "\(appState.advancedPBPValue)"])
                    }
                }

                HStack {
                    Picker("PBP input", selection: $state.advancedPBPInputValue) {
                        ForEach(appState.inputOptions) { o in
                            Text("\(o.label) (\(o.value))").tag(o.value)
                        }
                    }
                    Button("Applica") {
                        appState.runAdvancedDisplayCommand(["set", "pbp-input",
                                                            "\(appState.advancedPBPInputValue)"])
                    }
                }
            }

            Section("Get / Max / Chg") {
                Picker("Parametro", selection: $state.advancedQueryControl) {
                    ForEach(AppState.ScalarControl.allCases) { c in
                        Text(c.title).tag(c)
                    }
                }

                HStack {
                    Button("Get") {
                        appState.runAdvancedDisplayCommand(["get",
                            appState.advancedQueryControl.rawValue])
                    }
                    Button("Max") {
                        appState.runAdvancedDisplayCommand(["max",
                            appState.advancedQueryControl.rawValue])
                    }
                }

                HStack {
                    Stepper(value: $state.advancedDelta, in: -100...100, step: 1) {
                        Text("Delta: \(Int(appState.advancedDelta))")
                    }
                    Button("Chg") {
                        appState.runAdvancedDisplayCommand([
                            "chg",
                            appState.advancedQueryControl.rawValue,
                            "\(Int(appState.advancedDelta))"
                        ])
                    }
                }

                Text("Su alcuni monitor i comandi get/max/chg possono restituire valori non aggiornati.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Display") {
                HStack {
                    Button("Display list") {
                        appState.runDisplayListCommand(detailed: false)
                    }
                    Button("Display list (dettagliato)") {
                        appState.runDisplayListCommand(detailed: true)
                    }
                }
            }

            Section("Risposta") {
                Text(appState.advancedResponse.isEmpty ? "—" : appState.advancedResponse)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Log Tab

struct LogTab: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Form {
            Section("Comando") {
                Text(appState.lastCommand.isEmpty ? "—" : appState.lastCommand)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section("stdout") {
                ScrollView {
                    Text(appState.lastStdout.isEmpty ? "—" : appState.lastStdout)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 120)
            }

            Section("stderr / exit") {
                Text("exit=\(appState.lastExit)\n"
                     + (appState.lastStderr.isEmpty ? "—" : appState.lastStderr))
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
    }
}
