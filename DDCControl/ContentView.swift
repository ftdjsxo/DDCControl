import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var state = appState
        let mapped = appState.mappedLevels(from: Int(appState.brightness))

        Group {
            if appState.needsSetup {
                DependencySetupView()
            } else {
                VStack(alignment: .leading, spacing: 12) {

                    // Display picker
                    HStack {
                        Text("Display")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Button {
                            appState.refreshDisplays()
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .buttonStyle(.borderless)
                        .controlSize(.small)
                    }

                    Picker("Display", selection: $state.selectedDisplayIndex) {
                        ForEach(appState.displays) { d in
                            Text("[\(d.index)] \(d.name)").tag(d.index)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity)
                    .onChange(of: appState.selectedDisplayIndex) { _, newIndex in
                        appState.handleDisplaySelection(newIndex)
                    }

                    Divider()

                    // Brightness
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Luminosità", systemImage: "sun.max")
                            .font(.subheadline.weight(.medium))

                        HStack(spacing: 8) {
                            Image(systemName: "sun.min")
                                .foregroundStyle(.tertiary)
                                .font(.caption2)

                            Slider(value: $state.brightness, in: 0...100)
                                .controlSize(.regular)
                                .onChange(of: appState.brightness) { _, v in
                                    appState.snapMainBrightness(to: v)
                                }

                            Image(systemName: "sun.max")
                                .foregroundStyle(.tertiary)
                                .font(.caption2)

                            Text("\(Int(appState.brightness))%")
                                .font(.system(.body, design: .rounded).weight(.medium))
                                .monospacedDigit()
                                .frame(width: 40, alignment: .trailing)
                        }

                        Text("L \(mapped.luminance) · C \(mapped.contrast)")
                            .font(.caption2)
                            .foregroundStyle(.quaternary)
                    }

                    Divider()

                    // Buttons
                    HStack {
                        Button("Impostazioni…") {
                            openWindow(id: "settings")
                            NSApp.activate()
                        }
                        Spacer()
                        Button("Esci") {
                            NSApplication.shared.terminate(nil)
                        }
                        .keyboardShortcut("q")
                    }
                }
                .padding(14)
                .frame(width: 300)
            }
        }
        .onAppear {
            appState.setupIfNeeded()
        }
    }
}

// MARK: - Dependency Setup

struct DependencySetupView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 14) {
            Spacer()

            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 32))
                .foregroundStyle(.orange)

            Text("m1ddc non trovato")
                .font(.headline)

            Text("Per controllare i display è necessario m1ddc.\nVerrà installato automaticamente (Homebrew o compilazione).")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if appState.isRunningSetup {
                ProgressView()
                    .controlSize(.small)
                Text(setupPhaseLabel)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if !appState.setupLog.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView {
                        Text(appState.setupLog)
                            .font(.system(.caption2, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .id("setupLogBottom")
                    }
                    .frame(maxHeight: 80)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .onChange(of: appState.setupLog) { _, _ in
                        proxy.scrollTo("setupLogBottom", anchor: .bottom)
                    }
                }
            }

            setupActionView

            Spacer()
        }
        .padding(14)
        .frame(width: 300)
        .frame(minHeight: 200)
    }

    @ViewBuilder
    private var setupActionView: some View {
        switch appState.setupPhase {
        case .completed:
            Label("Installazione completata!", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.caption)
        case .failed(let msg):
            VStack(spacing: 6) {
                Label(msg, systemImage: "xmark.circle.fill")
                    .foregroundStyle(.red)
                    .font(.caption)
                Button("Riprova") { appState.runSetup() }
                    .controlSize(.small)
            }
        case .idle:
            Button("Installa m1ddc") { appState.runSetup() }
        default:
            EmptyView()
        }
    }

    private var setupPhaseLabel: String {
        switch appState.setupPhase {
        case .checking: "Verifica dipendenze…"
        case .installingCLT: "Installazione Command Line Tools… (conferma la finestra di sistema)"
        case .installingBrew: "Installazione Homebrew…"
        case .installingM1DDC: "Installazione m1ddc…"
        case .buildingFromSource: "Compilazione di m1ddc…"
        default: ""
        }
    }
}
