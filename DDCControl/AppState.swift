import SwiftUI

// MARK: - Model

struct DDCDisplay: Identifiable, Hashable {
    let index: Int
    let uuid: String
    let name: String
    var id: Int { index }
}

// MARK: - AppState

@Observable
final class AppState {

    // MARK: Enums & Types

    enum ScalarControl: String, CaseIterable, Identifiable {
        case luminance, contrast, red, green, blue, volume
        var id: String { rawValue }
        var title: String {
            switch self {
            case .luminance: "Luminosità"
            case .contrast:  "Contrasto"
            case .red:       "Rosso"
            case .green:     "Verde"
            case .blue:      "Blu"
            case .volume:    "Volume"
            }
        }
    }

    struct OptionItem: Identifiable, Hashable {
        let label: String
        let value: Int
        var id: Int { value }
    }

    enum SetupPhase: Equatable {
        case idle
        case checking
        case installingCLT
        case installingBrew
        case installingM1DDC
        case buildingFromSource
        case completed
        case failed(String)
    }

    // MARK: Display

    var displays: [DDCDisplay] = []
    var selectedDisplayIndex: Int = 0
    var selectedDisplayUUID: String = ""

    // MARK: Main slider

    var brightness: Double = 50

    // MARK: Settings sliders

    var settingsBrightness: Double = 50
    var settingsContrast: Double = 50
    var minBrightness: Double = 0
    var maxBrightness: Double = 100
    var minContrast: Double = 0
    var maxContrast: Double = 100

    // MARK: Advanced

    var customDisplayTarget: String = ""
    var advancedSetControl: ScalarControl = .luminance
    var advancedSetValue: Double = 50
    var advancedQueryControl: ScalarControl = .luminance
    var advancedDelta: Double = 5
    var advancedInputValue: Int = 17
    var advancedUseAltInput: Bool = false
    var advancedMuteValue: String = "on"
    var advancedPBPValue: Int = 0
    var advancedPBPInputValue: Int = 17
    var advancedResponse: String = ""

    // MARK: Log

    var lastCommand: String = ""
    var lastStdout: String = ""
    var lastStderr: String = ""
    var lastExit: Int32 = 0

    // MARK: Setup

    var needsSetup: Bool = false
    var setupPhase: SetupPhase = .idle
    var setupLog: String = ""

    // MARK: Sync guard

    var isSynchronizingSliders: Bool = false

    // MARK: Hotkeys

    let hotkeys = HotKeyManager()
    let hotkeyStep = 5

    // MARK: Static option lists

    let inputOptions: [OptionItem] = [
        .init(label: "DisplayPort 1", value: 15),
        .init(label: "DisplayPort 2", value: 16),
        .init(label: "HDMI 1", value: 17),
        .init(label: "HDMI 2", value: 18),
        .init(label: "USB-C / DP 3", value: 27),
    ]

    let inputAltOptions: [OptionItem] = [
        .init(label: "DisplayPort 1", value: 208),
        .init(label: "DisplayPort 2", value: 209),
        .init(label: "HDMI 1", value: 144),
        .init(label: "HDMI 2", value: 145),
        .init(label: "USB-C / DP 3", value: 210),
    ]

    let pbpOptions: [OptionItem] = [
        .init(label: "Off", value: 0),
        .init(label: "Finestra piccola", value: 33),
        .init(label: "Finestra grande", value: 34),
        .init(label: "Split 50/50", value: 36),
        .init(label: "Split 26/74", value: 43),
        .init(label: "Split 74/26", value: 44),
    ]

    // MARK: - Private

    @ObservationIgnored private var isSetUp = false
    @ObservationIgnored private var pendingTask: DispatchWorkItem?
    @ObservationIgnored private var pendingManualTask: DispatchWorkItem?

    private let defaults = UserDefaults.standard
    private let kSelectedUUID      = "ddccontrol.selectedDisplayUUID"
    private let kBrightness        = "ddccontrol.brightness"
    private let kSettingsBrightness = "ddccontrol.settingsBrightness"
    private let kSettingsContrast   = "ddccontrol.settingsContrast"
    private let kMinBrightness     = "ddccontrol.minBrightness"
    private let kMaxBrightness     = "ddccontrol.maxBrightness"
    private let kMinContrast       = "ddccontrol.minContrast"
    private let kMaxContrast       = "ddccontrol.maxContrast"
    private let kLastCommand       = "ddccontrol.lastCommand"
    private let kLastStdout        = "ddccontrol.lastStdout"
    private let kLastStderr        = "ddccontrol.lastStderr"
    private let kLastExit          = "ddccontrol.lastExit"

    private let brewPaths = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]

    /// Binary built from source as a fallback, stored inside the app's
    /// Application Support directory (no admin rights needed).
    @ObservationIgnored let appSupportM1DDCPath: String = {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("DDCControl", isDirectory: true)
        return base.appendingPathComponent("m1ddc").path
    }()

    /// All locations where a usable `m1ddc` binary may live, in priority order.
    private var m1ddcCandidates: [String] {
        ["/opt/homebrew/bin/m1ddc", "/usr/local/bin/m1ddc", appSupportM1DDCPath]
    }

    /// Resolves to the first existing `m1ddc` binary, falling back to the
    /// Homebrew location when none is installed yet.
    var m1ddcPath: String {
        m1ddcCandidates.first { FileManager.default.fileExists(atPath: $0) }
            ?? "/opt/homebrew/bin/m1ddc"
    }

    private var isM1DDCInstalled: Bool {
        m1ddcCandidates.contains { FileManager.default.fileExists(atPath: $0) }
    }

    var isRunningSetup: Bool {
        switch setupPhase {
        case .checking, .installingCLT, .installingBrew, .installingM1DDC, .buildingFromSource:
            return true
        default:
            return false
        }
    }

    // MARK: - Setup

    func setupIfNeeded() {
        guard !isSetUp else { return }
        isSetUp = true
        loadPersistedState()

        if !isM1DDCInstalled {
            needsSetup = true
            return
        }

        refreshDisplays()
        installHotkeys()
    }

    // MARK: - Hotkeys

    private func installHotkeys() {
        hotkeys.onMinus = { [weak self] in
            guard let self else { return }
            self.nudgeBrightness(by: -self.hotkeyStep)
        }
        hotkeys.onPlus = { [weak self] in
            guard let self else { return }
            self.nudgeBrightness(by: self.hotkeyStep)
        }
        hotkeys.install()
    }

    func nudgeBrightness(by delta: Int) {
        let current = Int(brightness)
        let next = max(0, min(100, current + delta))
        guard next != current else { return }
        brightness = Double(next)
        handleMainBrightnessChange(Double(next))
    }

    // MARK: - Snap helpers

    func snapMainBrightness(to newValue: Double) {
        let snapped = round(newValue)
        if brightness != snapped { brightness = snapped; return }
        handleMainBrightnessChange(snapped)
    }

    func snapSettingsBrightness(to newValue: Double) {
        let snapped = round(newValue)
        if settingsBrightness != snapped { settingsBrightness = snapped; return }
        handleSettingsBrightnessChange(snapped)
    }

    func snapSettingsContrast(to newValue: Double) {
        let snapped = round(newValue)
        if settingsContrast != snapped { settingsContrast = snapped; return }
        handleSettingsContrastChange(snapped)
    }

    func snapMinBrightness(to newValue: Double) {
        let snapped = round(newValue)
        if minBrightness != snapped { minBrightness = snapped; return }
        handleLimitsChanged()
    }

    func snapMaxBrightness(to newValue: Double) {
        let snapped = round(newValue)
        if maxBrightness != snapped { maxBrightness = snapped; return }
        handleLimitsChanged()
    }

    func snapMinContrast(to newValue: Double) {
        let snapped = round(newValue)
        if minContrast != snapped { minContrast = snapped; return }
        handleLimitsChanged()
    }

    func snapMaxContrast(to newValue: Double) {
        let snapped = round(newValue)
        if maxContrast != snapped { maxContrast = snapped; return }
        handleLimitsChanged()
    }

    func snapAdvancedSetValue(to newValue: Double) {
        let snapped = round(newValue)
        if advancedSetValue != snapped { advancedSetValue = snapped }
    }

    // MARK: - Change handlers

    func handleMainBrightnessChange(_ newValue: Double) {
        let master = Int(round(newValue))
        guard !isSynchronizingSliders else { return }
        syncSettingsFromMain(master: master)
        persistState(brightness: master)
        debounceSetLevels(master)
    }

    func handleSettingsBrightnessChange(_ newValue: Double) {
        normalizeSettings()
        guard !isSynchronizingSliders else { return }

        let master = masterValue(from: newValue, lower: minBrightness, upper: maxBrightness)
        isSynchronizingSliders = true
        brightness = Double(master)
        isSynchronizingSliders = false

        if advancedSetControl == .luminance {
            advancedSetValue = settingsBrightness
        }

        persistState(brightness: master)
        debounceSetManualLevels(luminance: Int(settingsBrightness),
                               contrast: Int(settingsContrast))
    }

    func handleSettingsContrastChange(_ newValue: Double) {
        normalizeSettings()
        guard !isSynchronizingSliders else { return }

        let master = masterValue(from: newValue, lower: minContrast, upper: maxContrast)
        isSynchronizingSliders = true
        brightness = Double(master)
        isSynchronizingSliders = false

        if advancedSetControl == .contrast {
            advancedSetValue = settingsContrast
        }

        persistState(brightness: master)
        debounceSetManualLevels(luminance: Int(settingsBrightness),
                               contrast: Int(settingsContrast))
    }

    func handleLimitsChanged() {
        normalizeSettings()
        syncSettingsFromMain(master: Int(round(brightness)))
        persistState()
        debounceSetLevels(Int(round(brightness)))
    }

    func handleDisplaySelection(_ newIndex: Int) {
        if let d = displays.first(where: { $0.index == newIndex }) {
            selectedDisplayUUID = d.uuid
            persistState()
        }
    }

    func handleAdvancedSetControlChange(_ control: ScalarControl) {
        switch control {
        case .luminance: advancedSetValue = settingsBrightness
        case .contrast:  advancedSetValue = settingsContrast
        default: break
        }
    }

    func handleAdvancedInputToggle() {
        let options = advancedUseAltInput ? inputAltOptions : inputOptions
        if !options.contains(where: { $0.value == advancedInputValue }) {
            advancedInputValue = options.first?.value ?? advancedInputValue
        }
    }

    // MARK: - Sync

    func syncSettingsFromMain(master: Int) {
        let mapped = mappedLevels(from: master)

        isSynchronizingSliders = true
        settingsBrightness = Double(mapped.luminance)
        settingsContrast   = Double(mapped.contrast)
        isSynchronizingSliders = false

        switch advancedSetControl {
        case .luminance: advancedSetValue = settingsBrightness
        case .contrast:  advancedSetValue = settingsContrast
        default: break
        }
    }

    // MARK: - Mapping

    func mappedLevels(from master: Int) -> (luminance: Int, contrast: Int) {
        let clamped = max(0, min(100, master))
        let t = Double(clamped) / 100.0
        let lum = Int(round(minBrightness + t * (maxBrightness - minBrightness)))
        let con = Int(round(minContrast   + t * (maxContrast   - minContrast)))
        return (max(0, min(100, lum)), max(0, min(100, con)))
    }

    func masterValue(from value: Double, lower: Double, upper: Double) -> Int {
        let pos = normalizedPosition(value: value, lower: lower, upper: upper)
        return Int(round(pos * 100.0))
    }

    private func normalizedPosition(value: Double, lower: Double, upper: Double) -> Double {
        guard upper > lower else { return 0 }
        return (clamp(value, lower: lower, upper: upper) - lower) / (upper - lower)
    }

    // MARK: - Debounce

    private func debounceSetLevels(_ value: Int) {
        pendingTask?.cancel()
        let task = DispatchWorkItem { [weak self] in self?.setLevels(value) }
        pendingTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: task)
    }

    private func debounceSetManualLevels(luminance: Int, contrast: Int) {
        pendingManualTask?.cancel()
        let task = DispatchWorkItem { [weak self] in
            self?.setDisplayLevels(luminance: luminance, contrast: contrast)
        }
        pendingManualTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: task)
    }

    // MARK: - Display commands

    func refreshDisplays() {
        let (out, err, cmd, status) = runProcess(m1ddcPath, ["display", "list", "detailed"])
        updateLog(cmd: cmd, out: out, err: err, status: status)

        let parsed = parseDisplayList(out)
        applyParsedDisplays(parsed)

        if selectedDisplayIndex > 0 {
            let value = Int(brightness)
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.setLevels(value)
            }
        }
    }

    private func applyParsedDisplays(_ parsed: [DDCDisplay]) {
        displays = parsed

        if !selectedDisplayUUID.isEmpty,
           let match = parsed.first(where: { $0.uuid == selectedDisplayUUID }) {
            selectedDisplayIndex = match.index
        } else if selectedDisplayIndex == 0 {
            selectedDisplayIndex = parsed.first?.index ?? 0
            selectedDisplayUUID  = parsed.first?.uuid ?? ""
        } else if !parsed.contains(where: { $0.index == selectedDisplayIndex }) {
            selectedDisplayIndex = parsed.first?.index ?? 0
            selectedDisplayUUID  = parsed.first?.uuid ?? ""
        } else {
            selectedDisplayUUID = parsed.first(where: { $0.index == selectedDisplayIndex })?.uuid
                                 ?? selectedDisplayUUID
        }

        persistState()
    }

    private func setLevels(_ value: Int) {
        let mapped = mappedLevels(from: value)
        setDisplayLevels(luminance: mapped.luminance, contrast: mapped.contrast)
    }

    private func setDisplayLevels(luminance: Int, contrast: Int) {
        let lum = max(0, min(100, luminance))
        let con = max(0, min(100, contrast))

        let lumResult = runSingleDisplayCommand(["set", "luminance", "\(lum)"])
        if lumResult.3 != 0 {
            updateLog(cmd: lumResult.2, out: lumResult.0, err: lumResult.1, status: lumResult.3)
            return
        }

        let conResult = runSingleDisplayCommand(["set", "contrast", "\(con)"])

        updateLog(
            cmd: lumResult.2 + "\n" + conResult.2,
            out: lumResult.0 + "\n" + conResult.0,
            err: lumResult.1 + "\n" + conResult.1,
            status: conResult.3 != 0 ? conResult.3 : 0
        )
    }

    func runAdvancedSetCommand() {
        let value = Int(round(advancedSetValue))
        let command = ["set", advancedSetControl.rawValue, "\(value)"]

        runAdvancedDisplayCommand(command) { [weak self] in
            guard let self else { return }
            switch self.advancedSetControl {
            case .luminance:
                self.isSynchronizingSliders = true
                self.settingsBrightness = Double(value)
                self.brightness = Double(self.masterValue(from: Double(value),
                                                         lower: self.minBrightness,
                                                         upper: self.maxBrightness))
                self.isSynchronizingSliders = false
            case .contrast:
                self.isSynchronizingSliders = true
                self.settingsContrast = Double(value)
                self.brightness = Double(self.masterValue(from: Double(value),
                                                         lower: self.minContrast,
                                                         upper: self.maxContrast))
                self.isSynchronizingSliders = false
            default: break
            }
            self.persistState()
        }
    }

    func runAdvancedDisplayCommand(_ command: [String], onSuccess: (() -> Void)? = nil) {
        let customTarget = customDisplayTarget.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = customTarget.isEmpty ? nil : customTarget

        let result = runSingleDisplayCommand(command, customTarget: target)
        updateLog(cmd: result.2, out: result.0, err: result.1, status: result.3)
        updateAdvancedResponse(out: result.0, err: result.1, status: result.3)

        if result.3 == 0 { onSuccess?() }
    }

    func runDisplayListCommand(detailed: Bool) {
        let args = detailed ? ["display", "list", "detailed"] : ["display", "list"]
        let (out, err, cmd, status) = runProcess(m1ddcPath, args)

        updateLog(cmd: cmd, out: out, err: err, status: status)
        updateAdvancedResponse(out: out, err: err, status: status)

        if status == 0 { applyParsedDisplays(parseDisplayList(out)) }
    }

    func runSingleDisplayCommand(_ command: [String],
                                 customTarget: String? = nil) -> (String, String, String, Int32) {
        let candidates = displayCandidates(customTarget: customTarget)
        guard let firstTarget = candidates.first else {
            return ("", "(no display selected)", "(no display selected)", -1)
        }

        var bestStatus: Int32 = -1
        var bestCmd = "", bestOut = "", bestErr = ""

        for target in candidates {
            let args = ["display", target] + command
            let (out, err, cmd, status) = runProcess(m1ddcPath, args)

            if status == 0 { return (out, err, cmd, status) }

            bestStatus = status; bestCmd = cmd; bestOut = out; bestErr = err

            if err.contains("The specified display does not exist") { continue }
            break
        }

        if bestErr.contains("The specified display does not exist") {
            let (listOut, listErr, listCmd, listStatus) = runProcess(m1ddcPath, ["display", "list"])
            if listStatus == 0 {
                let parsed = parseDisplayList(listOut)
                if let first = parsed.first {
                    DispatchQueue.main.async { [weak self] in
                        self?.applyParsedDisplays(parsed)
                    }
                    let retryArgs = ["display", "\(first.index)"] + command
                    let (rOut, rErr, rCmd, rStatus) = runProcess(m1ddcPath, retryArgs)
                    return (listOut + "\n" + rOut,
                            listErr + "\n" + rErr,
                            listCmd + "\n" + rCmd,
                            rStatus)
                }
            }
        }

        let fallbackCmd = bestCmd.isEmpty
            ? (["display", firstTarget] + command).joined(separator: " ")
            : bestCmd
        return (bestOut, bestErr, fallbackCmd, bestStatus)
    }

    func displayCandidates(customTarget: String? = nil) -> [String] {
        var ordered: [String] = []

        if let customTarget {
            let trimmed = customTarget.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { ordered.append(trimmed) }
        }

        if !selectedDisplayUUID.isEmpty {
            ordered.append(selectedDisplayUUID)
            ordered.append("uuid:\(selectedDisplayUUID)")
        }
        if selectedDisplayIndex > 0 {
            ordered.append("\(selectedDisplayIndex)")
        }

        var seen: Set<String> = []
        return ordered.filter { seen.insert($0).inserted }
    }

    private func updateAdvancedResponse(out: String, err: String, status: Int32) {
        let trimmedOut = out.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedErr = err.trimmingCharacters(in: .whitespacesAndNewlines)

        if status == 0 {
            advancedResponse = trimmedOut.isEmpty ? "(ok)" : trimmedOut
        } else {
            let msg = !trimmedErr.isEmpty ? trimmedErr
                    : (trimmedOut.isEmpty ? "(errore sconosciuto)" : trimmedOut)
            advancedResponse = "exit=\(status)\n\(msg)"
        }
    }

    // MARK: - Dependency Setup

    private var detectedBrewPath: String? {
        brewPaths.first { FileManager.default.fileExists(atPath: $0) }
    }

    func runSetup() {
        guard !isRunningSetup else { return }
        setupLog = ""
        setupPhase = .checking

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.performSetup()
        }
    }

    private func performSetup() {
        appendSetupLog("Verifica dipendenze…")

        // Already there? Nothing to do.
        if isM1DDCInstalled {
            finishSetupSuccessfully()
            return
        }

        // Step 1 — Command Line Tools are required both to build m1ddc and to
        // run the Homebrew installer non-interactively.
        if !ensureCommandLineTools() {
            failSetup("Command Line Tools non installati. Riprova dopo averli installati.")
            return
        }

        if isM1DDCInstalled {
            finishSetupSuccessfully()
            return
        }

        // Step 2 — Fast path: use Homebrew if it is already available.
        if let brewPath = detectedBrewPath {
            appendSetupLog("✓ Homebrew trovato: \(brewPath)")
            DispatchQueue.main.async { self.setupPhase = .installingM1DDC }
            appendSetupLog("Installazione m1ddc via Homebrew…")
            if installM1DDCViaBrew(brewPath: brewPath), isM1DDCInstalled {
                finishSetupSuccessfully()
                return
            }
            appendSetupLog("Homebrew non è riuscito a installare m1ddc, provo a compilarlo.")
        }

        // Step 3 — Self-contained fallback: build m1ddc from source.
        // Requires only the Command Line Tools and no admin password.
        DispatchQueue.main.async { self.setupPhase = .buildingFromSource }
        appendSetupLog("Compilazione di m1ddc dal codice sorgente…")
        if buildM1DDCFromSource(), isM1DDCInstalled {
            finishSetupSuccessfully()
            return
        }

        // Step 4 — Last resort: install Homebrew, then install m1ddc.
        DispatchQueue.main.async { self.setupPhase = .installingBrew }
        appendSetupLog("Installazione di Homebrew…")
        appendSetupLog("(verrà richiesta la password di amministratore)")

        guard installHomebrew(), let brewPath = detectedBrewPath else {
            failSetup("Impossibile installare m1ddc automaticamente.")
            return
        }
        appendSetupLog("✓ Homebrew installato")

        DispatchQueue.main.async { self.setupPhase = .installingM1DDC }
        appendSetupLog("Installazione m1ddc via Homebrew…")
        if installM1DDCViaBrew(brewPath: brewPath), isM1DDCInstalled {
            finishSetupSuccessfully()
        } else {
            failSetup("Installazione m1ddc fallita.")
        }
    }

    private func finishSetupSuccessfully() {
        appendSetupLog("✓ m1ddc pronto: \(m1ddcPath)")
        DispatchQueue.main.async {
            self.setupPhase = .completed
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self.needsSetup = false
                self.refreshDisplays()
                self.installHotkeys()
            }
        }
    }

    private func failSetup(_ message: String) {
        appendSetupLog("✗ \(message)")
        DispatchQueue.main.async { self.setupPhase = .failed(message) }
    }

    // MARK: Command Line Tools

    private func commandLineToolsInstalled() -> Bool {
        let (out, _, _, status) = runProcess("/usr/bin/xcode-select", ["-p"])
        let path = out.trimmingCharacters(in: .whitespacesAndNewlines)
        return status == 0 && !path.isEmpty
            && FileManager.default.fileExists(atPath: path)
    }

    /// Triggers the system Command Line Tools installer (shows the macOS
    /// confirmation dialog) and waits until the tools become available.
    private func ensureCommandLineTools() -> Bool {
        if commandLineToolsInstalled() { return true }

        DispatchQueue.main.async { self.setupPhase = .installingCLT }
        appendSetupLog("Command Line Tools mancanti.")
        appendSetupLog("Conferma la finestra di sistema per installarli (può richiedere alcuni minuti).")

        _ = runProcess("/usr/bin/xcode-select", ["--install"])

        // Poll until the user finishes the installation, up to ~20 minutes.
        let deadline = Date().addingTimeInterval(20 * 60)
        while Date() < deadline {
            Thread.sleep(forTimeInterval: 5)
            if commandLineToolsInstalled() {
                appendSetupLog("✓ Command Line Tools installati")
                return true
            }
        }
        appendSetupLog("Tempo scaduto in attesa dei Command Line Tools.")
        return false
    }

    // MARK: Build from source

    /// Downloads the m1ddc source and compiles it with `make`, installing the
    /// resulting binary into Application Support. Needs only the CLT.
    private func buildM1DDCFromSource() -> Bool {
        let dest = appSupportM1DDCPath
        let destDir = (dest as NSString).deletingLastPathComponent
        let script = """
        set -e
        TMP=$(/usr/bin/mktemp -d)
        trap '/bin/rm -rf "$TMP"' EXIT
        cd "$TMP"
        /usr/bin/curl -fsSL "https://github.com/waydabber/m1ddc/archive/refs/heads/main.tar.gz" -o src.tar.gz
        /usr/bin/tar xzf src.tar.gz
        cd m1ddc-main
        /usr/bin/make
        /bin/mkdir -p "\(destDir)"
        /bin/cp -f m1ddc "\(dest)"
        /bin/chmod +x "\(dest)"
        """
        let (out, err, _, status) = runProcess("/bin/bash", ["-c", script])

        let trimOut = out.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimErr = err.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimOut.isEmpty { appendSetupLog(trimOut) }
        if !trimErr.isEmpty { appendSetupLog(trimErr) }

        let ok = status == 0 && FileManager.default.fileExists(atPath: dest)
        if ok { appendSetupLog("✓ m1ddc compilato in \(dest)") }
        return ok
    }

    private func installHomebrew() -> Bool {
        let username = NSUserName()

        // Create /opt/homebrew with admin privileges (macOS shows password dialog)
        let mkdirCmd = "mkdir -p /opt/homebrew && chown -R \(username):admin /opt/homebrew"
        let (_, mkdirErr, _, mkdirStatus) = runProcess("/usr/bin/osascript", [
            "-e",
            "do shell script \"\(mkdirCmd)\" with administrator privileges"
        ])

        if mkdirStatus != 0 {
            appendSetupLog("Errore creazione directory: \(mkdirErr)")
            return false
        }

        // Download and run the Homebrew installer (non-interactive)
        let installCmd = "export NONINTERACTIVE=1 && /usr/bin/curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh | /bin/bash"
        let (out, err, _, status) = runProcess("/bin/bash", ["-c", installCmd])

        let trimOut = out.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimErr = err.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimOut.isEmpty { appendSetupLog(trimOut) }
        if !trimErr.isEmpty { appendSetupLog(trimErr) }

        return status == 0
    }

    private func installM1DDCViaBrew(brewPath: String) -> Bool {
        let (out, err, _, status) = runProcess(brewPath, ["install", "m1ddc"])

        let trimOut = out.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimErr = err.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimOut.isEmpty { appendSetupLog(trimOut) }
        if !trimErr.isEmpty { appendSetupLog(trimErr) }

        return status == 0
    }

    private func appendSetupLog(_ text: String) {
        DispatchQueue.main.async { [weak self] in
            self?.setupLog += text + "\n"
        }
    }

    // MARK: - Process runner

    func runProcess(_ executable: String, _ args: [String]) -> (String, String, String, Int32) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = args

        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError  = stderr

        let cmd = ([executable] + args).joined(separator: " ")

        do { try process.run() } catch {
            return ("", "Failed to run: \(error)", cmd, -1)
        }

        process.waitUntilExit()

        let out = String(data: stdout.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let err = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""

        return (out, err, cmd, process.terminationStatus)
    }

    private func updateLog(cmd: String, out: String, err: String, status: Int32) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.lastCommand = cmd
            self.lastStdout  = out.trimmingCharacters(in: .whitespacesAndNewlines)
            self.lastStderr  = err.trimmingCharacters(in: .whitespacesAndNewlines)
            self.lastExit    = status
            self.persistLog()
        }
    }

    // MARK: - Normalization

    func normalizeSettings() {
        minBrightness = clamp(minBrightness, lower: 0, upper: 100)
        maxBrightness = clamp(maxBrightness, lower: minBrightness, upper: 100)
        minContrast   = clamp(minContrast,   lower: 0, upper: 100)
        maxContrast   = clamp(maxContrast,   lower: minContrast, upper: 100)

        settingsBrightness = clamp(settingsBrightness, lower: minBrightness, upper: maxBrightness)
        settingsContrast   = clamp(settingsContrast,   lower: minContrast,   upper: maxContrast)
        brightness         = clamp(brightness,         lower: 0, upper: 100)
    }

    private func clamp(_ value: Double, lower: Double, upper: Double) -> Double {
        max(lower, min(upper, value))
    }

    // MARK: - Persistence

    func loadPersistedState() {
        let saved = defaults.integer(forKey: kBrightness)
        if saved != 0 || defaults.object(forKey: kBrightness) != nil {
            brightness = Double(max(0, min(100, saved)))
        }

        selectedDisplayUUID = defaults.string(forKey: kSelectedUUID) ?? ""

        if defaults.object(forKey: kSettingsBrightness) != nil {
            settingsBrightness = defaults.double(forKey: kSettingsBrightness)
        } else {
            settingsBrightness = brightness
        }

        if defaults.object(forKey: kSettingsContrast) != nil {
            settingsContrast = defaults.double(forKey: kSettingsContrast)
        }

        if defaults.object(forKey: kMinBrightness) != nil { minBrightness = defaults.double(forKey: kMinBrightness) }
        if defaults.object(forKey: kMaxBrightness) != nil { maxBrightness = defaults.double(forKey: kMaxBrightness) }
        if defaults.object(forKey: kMinContrast)   != nil { minContrast   = defaults.double(forKey: kMinContrast)   }
        if defaults.object(forKey: kMaxContrast)   != nil { maxContrast   = defaults.double(forKey: kMaxContrast)   }

        normalizeSettings()
        syncSettingsFromMain(master: Int(round(brightness)))
        advancedSetValue = settingsBrightness

        let availableInputs = advancedUseAltInput ? inputAltOptions : inputOptions
        if !availableInputs.contains(where: { $0.value == advancedInputValue }) {
            advancedInputValue = availableInputs.first?.value ?? 17
        }

        lastCommand = defaults.string(forKey: kLastCommand) ?? ""
        lastStdout  = defaults.string(forKey: kLastStdout)  ?? ""
        lastStderr  = defaults.string(forKey: kLastStderr)  ?? ""
        lastExit    = Int32(defaults.integer(forKey: kLastExit))
    }

    func persistState(brightness: Int? = nil) {
        if let b = brightness {
            defaults.set(max(0, min(100, b)), forKey: kBrightness)
        } else {
            defaults.set(Int(self.brightness), forKey: kBrightness)
        }
        defaults.set(selectedDisplayUUID, forKey: kSelectedUUID)
        defaults.set(settingsBrightness,  forKey: kSettingsBrightness)
        defaults.set(settingsContrast,    forKey: kSettingsContrast)
        defaults.set(minBrightness,       forKey: kMinBrightness)
        defaults.set(maxBrightness,       forKey: kMaxBrightness)
        defaults.set(minContrast,         forKey: kMinContrast)
        defaults.set(maxContrast,         forKey: kMaxContrast)
    }

    private func persistLog() {
        defaults.set(lastCommand,     forKey: kLastCommand)
        defaults.set(lastStdout,      forKey: kLastStdout)
        defaults.set(lastStderr,      forKey: kLastStderr)
        defaults.set(Int(lastExit),   forKey: kLastExit)
    }

    // MARK: - Parsing

    func parseDisplayList(_ text: String) -> [DDCDisplay] {
        var result: [DDCDisplay] = []

        for rawLine in text.split(separator: "\n") {
            let line = String(rawLine)

            guard let lb = line.firstIndex(of: "["),
                  let rb = line.firstIndex(of: "]"),
                  lb < rb else { continue }

            let idxStr = String(line[line.index(after: lb)..<rb]).trimmingCharacters(in: .whitespaces)
            guard let idx = Int(idxStr) else { continue }

            guard let open  = line.firstIndex(of: "("),
                  let close = line.firstIndex(of: ")"),
                  open < close else { continue }

            let uuid = String(line[line.index(after: open)..<close]).trimmingCharacters(in: .whitespaces)

            let nameStart = line.index(after: rb)
            let name = String(line[nameStart..<open]).trimmingCharacters(in: .whitespaces)

            result.append(DDCDisplay(index: idx, uuid: uuid,
                                     name: name.isEmpty ? "(unknown)" : name))
        }

        return result.sorted { $0.index < $1.index }
    }
}
