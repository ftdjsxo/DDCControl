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
    @State private var showLog = false
    @State private var iconPulse = false

    var body: some View {
        VStack(spacing: 0) {

            // ── Hero ──────────────────────────────────────────────
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(heroTint.opacity(0.12))
                        .frame(width: 60, height: 60)
                    Image(systemName: heroIcon)
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(heroTint)
                        .scaleEffect(iconPulse ? 1.08 : 1.0)
                }
                .animation(
                    appState.isRunningSetup
                        ? .easeInOut(duration: 1.0).repeatForever(autoreverses: true)
                        : .default,
                    value: iconPulse
                )
                .onAppear { iconPulse = appState.isRunningSetup }
                .onChange(of: appState.isRunningSetup) { _, running in
                    iconPulse = running
                }

                Text(heroTitle)
                    .font(.headline)
                    .multilineTextAlignment(.center)

                Text(heroSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 240)
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 18)

            // ── Step indicator ────────────────────────────────────
            if appState.isRunningSetup {
                SetupStepsView()
                    .environment(appState)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)

                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(heroTint)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 4)

                Text(phaseCaption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
            }

            // ── Action ────────────────────────────────────────────
            actionView
                .padding(.horizontal, 20)
                .padding(.bottom, 20)

            // ── Log (collapsibile) ────────────────────────────────
            if !appState.setupLog.isEmpty {
                Divider()
                DisclosureGroup(isExpanded: $showLog) {
                    ScrollViewReader { proxy in
                        ScrollView {
                            Text(appState.setupLog)
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                                .padding(6)
                                .id("logEnd")
                        }
                        .frame(maxHeight: 80)
                        .background(Color(nsColor: .textBackgroundColor).opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .onChange(of: appState.setupLog) { _, _ in
                            proxy.scrollTo("logEnd", anchor: .bottom)
                        }
                    }
                    .padding(.top, 6)
                } label: {
                    Label("Dettagli tecnici", systemImage: "terminal")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
        .frame(width: 300)
    }

    // MARK: Hero helpers

    private var heroIcon: String {
        switch appState.setupPhase {
        case .completed:     "checkmark.circle.fill"
        case .failed:        "exclamationmark.circle.fill"
        case .installingCLT: "clock.badge.questionmark"
        default:             "display.and.arrow.down"
        }
    }

    private var heroTint: Color {
        switch appState.setupPhase {
        case .completed: .green
        case .failed:    .red
        case .installingCLT: .orange
        default:         .accentColor
        }
    }

    private var heroTitle: String {
        switch appState.setupPhase {
        case .idle:
            "Un piccolo passo prima di iniziare"
        case .checking, .installingBrew, .installingM1DDC, .buildingFromSource:
            "Stiamo preparando tutto…"
        case .installingCLT:
            "Conferma la finestra di sistema"
        case .completed:
            "Tutto pronto!"
        case .failed:
            "Qualcosa è andato storto"
        }
    }

    private var heroSubtitle: String {
        switch appState.setupPhase {
        case .idle:
            "DDCControl ha bisogno di uno strumento per parlare con i tuoi monitor. Lo installiamo automaticamente, senza intervento manuale."
        case .checking:
            "Stiamo controllando cosa è già presente sul tuo Mac."
        case .installingCLT:
            "È comparsa una finestra di sistema. Clicca su \"Installa\" e attendi il completamento: ci vorranno alcuni minuti."
        case .installingBrew:
            "Stiamo configurando il gestore di pacchetti. Potrebbe comparire una richiesta di password."
        case .installingM1DDC:
            "Quasi fatto! Stiamo installando lo strumento per controllare i tuoi monitor."
        case .buildingFromSource:
            "Stiamo compilando lo strumento direttamente sul tuo Mac. Richiede circa un minuto."
        case .completed:
            "DDCControl è pronto a controllare la luminosità e il contrasto dei tuoi monitor."
        case .failed:
            "Non è stato possibile completare l'installazione automatica. Puoi riprovare o consultare i dettagli qui sotto."
        }
    }

    private var phaseCaption: String {
        switch appState.setupPhase {
        case .checking:          "Verifica in corso…"
        case .installingCLT:     "In attesa del completamento dell'installazione…"
        case .installingBrew:    "Configurazione Homebrew…"
        case .installingM1DDC:   "Download e installazione…"
        case .buildingFromSource:"Compilazione in corso…"
        default:                 ""
        }
    }

    // MARK: Action

    @ViewBuilder
    private var actionView: some View {
        switch appState.setupPhase {
        case .idle:
            Button {
                appState.runSetup()
            } label: {
                Label("Configura automaticamente", systemImage: "wand.and.stars")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

        case .failed:
            Button {
                appState.runSetup()
            } label: {
                Label("Riprova", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)

        default:
            EmptyView()
        }
    }
}

// MARK: - Setup step state (shared)

private enum SetupStepState { case waiting, active, done }

// MARK: - Setup Steps Indicator

private struct SetupStepsView: View {
    @Environment(AppState.self) private var appState

    private struct Step {
        let label: String
        let phases: [AppState.SetupPhase]
    }

    private let steps: [Step] = [
        Step(label: "Verifica",      phases: [.checking]),
        Step(label: "Preparazione",  phases: [.installingCLT]),
        Step(label: "Installazione", phases: [.installingBrew, .installingM1DDC, .buildingFromSource]),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                let state = stepState(step)
                StepDot(label: step.label, state: state)
                if i < steps.count - 1 {
                    Rectangle()
                        .fill(state == .done ? Color.accentColor : Color.secondary.opacity(0.25))
                        .frame(height: 1.5)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func stepState(_ step: Step) -> SetupStepState {
        let order = steps.flatMap(\.phases)
        guard let currentIdx = order.firstIndex(of: appState.setupPhase) else {
            // completed or failed: all done
            if case .completed = appState.setupPhase { return .done }
            return .waiting
        }
        let stepMin = step.phases.compactMap { order.firstIndex(of: $0) }.min() ?? 0
        let stepMax = step.phases.compactMap { order.firstIndex(of: $0) }.max() ?? 0
        if currentIdx > stepMax  { return .done }
        if currentIdx >= stepMin { return .active }
        return .waiting
    }
}

private struct StepDot: View {
    let label: String
    let state: SetupStepState

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(circleColor)
                    .frame(width: 20, height: 20)
                if state == .done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                } else if state == .active {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 7, height: 7)
                } else {
                    Circle()
                        .strokeBorder(Color.secondary.opacity(0.35), lineWidth: 1.5)
                        .frame(width: 20, height: 20)
                }
            }
            Text(label)
                .font(.system(size: 9, weight: state == .active ? .semibold : .regular))
                .foregroundStyle(state == .waiting ? .tertiary : .secondary)
        }
    }

    private var circleColor: Color {
        switch state {
        case .done, .active: .accentColor
        case .waiting:       .clear
        }
    }
}
