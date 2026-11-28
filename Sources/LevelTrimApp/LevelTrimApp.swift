import SwiftUI
import AppKit
import LevelTrimCore

@main
struct LevelTrimApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    private var model: AppModel { delegate.model }
    var body: some Scene {
        WindowGroup {
            MainView(model: model)
        }
        .defaultSize(width: 600, height: 480)
        .commands { AboutCommand() }
        Settings { PreferencesView(model: model) }
        Window("About LevelTrim", id: "about") { AboutView() }
            .windowResizability(.contentSize)
            .windowStyle(.hiddenTitleBar)
            .restorationBehavior(.disabled)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Owned here so files opened from Finder, the Dock or `open` reach the queue even before
    /// the window exists. macOS delivers every file of one Open With in a single call;
    /// SwiftUI's onOpenURL passed on only the first of them.
    let model = AppModel()

    func application(_ application: NSApplication, open urls: [URL]) {
        model.add(urls)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct Job: Identifiable {
    let id = UUID()
    let input: URL
    var status = "Ready"
    var result: ProcessingResult?
    var failed = false
}

@MainActor
@Observable
final class AppModel {
    var settings: ProcessingSettings {
        didSet { if let data = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(data, forKey: "processingSettings") } }
    }
    var jobs: [Job] = []
    var busy = false
    var progress = 0.0
    var stage = "Ready"
    var outputDirectory: URL?
    @ObservationIgnored private var worker: Task<ProcessingResult, Error>?
    @ObservationIgnored private var runner: Task<Void, Never>?

    init() {
        settings = UserDefaults.standard.data(forKey: "processingSettings")
            .flatMap { try? JSONDecoder().decode(ProcessingSettings.self, from: $0) } ?? ProcessingSettings()
    }

    /// Adds files to the queue. During a run they join the end of the queue and are processed in
    /// the same run, with the settings the run started with.
    func add(_ urls: [URL]) {
        for url in urls where url.isFileURL && !jobs.contains(where: { $0.input == url }) {
            jobs.append(Job(input: url))
        }
    }

    func chooseFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.message = "Choose audio files. Formats are decoded by macOS."
        if panel.runModal() == .OK { add(panel.urls) }
    }

    func chooseOutput() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.message = "Choose where to save processed audio."
        if panel.runModal() == .OK { outputDirectory = panel.url }
    }

    func start() {
        guard !busy, jobs.contains(where: { $0.result == nil }) else { return }
        busy = true
        progress = 0
        let snapshot = settings
        let destination = outputDirectory
        runner = Task { [self] in
            // Walk the queue by job ID, so files added during the run are picked up too.
            // Each unfinished job is tried once per run; a failed one waits for the next Process.
            var attempted = Set<UUID>()
            while !Task.isCancelled,
                  let job = jobs.first(where: { $0.result == nil && !attempted.contains($0.id) }) {
                let id = job.id, input = job.input
                attempted.insert(id)
                update(id) { $0.failed = false; $0.status = "Processing" }
                progress = 0
                let task = Task.detached(priority: .userInitiated) {
                    let scopedInput = input.startAccessingSecurityScopedResource()
                    let folder = destination ?? input.deletingLastPathComponent()
                    let scopedOutput = folder.startAccessingSecurityScopedResource()
                    defer {
                        if scopedInput { input.stopAccessingSecurityScopedResource() }
                        if scopedOutput { folder.stopAccessingSecurityScopedResource() }
                    }
                    return try AudioProcessor.process(input: input, outputDirectory: folder, settings: snapshot) { fraction, message in
                        Task { @MainActor [weak self] in
                            guard let self, self.busy,
                                  self.jobs.first(where: { $0.id == id })?.status == "Processing" else { return }
                            self.progress = fraction
                            self.stage = message
                        }
                    }
                }
                worker = task
                do {
                    let result = try await task.value
                    update(id) {
                        $0.result = result
                        $0.status = result.shortenedPauses == 0 ? "Finished" : "Finished · \(result.shortenedPauses) pauses shortened"
                    }
                } catch is CancellationError {
                    update(id) { $0.status = "Canceled" }
                    break
                } catch {
                    update(id) { $0.status = error.localizedDescription; $0.failed = true }
                }
            }
            worker = nil
            busy = false
            stage = Task.isCancelled ? "Canceled" : "Finished"
            runner = nil
        }
    }

    private func update(_ id: UUID, _ change: (inout Job) -> Void) {
        if let index = jobs.firstIndex(where: { $0.id == id }) { change(&jobs[index]) }
    }

    func cancel() { runner?.cancel(); worker?.cancel(); stage = "Canceling…" }
}

struct MainView: View {
    @Bindable var model: AppModel
    @State private var targeted = false
    var body: some View {
        VStack(spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("LevelTrim").font(.title.bold())
                    Text("Even levels. Shorter pauses.").foregroundStyle(.secondary)
                }
                Spacer()
                SettingsLink { Image(systemName: "gearshape").font(.title3) }
                    .buttonStyle(.plain).help("Settings (⌘,)")
            }
            Picker("Processing", selection: $model.settings.mode) {
                ForEach(ProcessingMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented).disabled(model.busy)
            if model.jobs.isEmpty {
                Button(action: model.chooseFiles) {
                    VStack(spacing: 12) {
                        PixelDisk(size: 96)
                        Text("Drop audio here").font(.headline)
                        Text("or click to choose files").foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(targeted ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [6])))
            } else {
                List(model.jobs) { job in
                    HStack {
                        Image(systemName: job.result != nil ? "checkmark.circle" : job.failed ? "exclamationmark.triangle" : "waveform")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(job.input.lastPathComponent).lineLimit(1)
                            Text(job.status).font(.caption).foregroundStyle(job.failed ? .red : .secondary).textSelection(.enabled)
                            if let result = job.result {
                                Text("\(result.originalDuration.formatted(.number.precision(.fractionLength(1)))) s → \(result.outputDuration.formatted(.number.precision(.fractionLength(1)))) s")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if let result = job.result {
                            Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([result.outputURL]) }
                        }
                    }.padding(.vertical, 4)
                }.clipShape(RoundedRectangle(cornerRadius: 8))
            }
            HStack {
                Text("Export").foregroundStyle(.secondary)
                Picker("Export format", selection: $model.settings.outputFormat) {
                    ForEach(OutputFormat.allCases) { Text($0.rawValue).tag($0) }
                }.labelsHidden().frame(width: 150).disabled(model.busy)
                Spacer()
                Button(model.outputDirectory?.lastPathComponent ?? "Beside original") { model.chooseOutput() }
                    .disabled(model.busy).help(model.outputDirectory?.path ?? "Save a new file beside each original")
            }
            if model.busy {
                ProgressView(value: model.progress)
                HStack {
                    Text(model.stage).font(.caption)
                    Spacer()
                    Button("Add files…", action: model.chooseFiles)
                    Button("Cancel", action: model.cancel)
                }
            } else {
                HStack {
                    Button("Add files…", action: model.chooseFiles)
                    if !model.jobs.isEmpty { Button("Clear") { model.jobs = [] } }
                    Spacer()
                    Button("Process", action: model.start)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(!model.jobs.contains(where: { $0.result == nil }))
                }
            }
            Text("Originals are never changed · Each result is saved as a new file")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .padding(24).frame(minWidth: 560, minHeight: 440)
        .dropDestination(for: URL.self) { urls, _ in
            model.add(urls)
            return !urls.isEmpty
        } isTargeted: { targeted = $0 }
    }
}

struct PreferencesView: View {
    @Bindable var model: AppModel
    var body: some View {
        Form {
            Section("Truncate silence") {
                TextField("Threshold (dB)", value: $model.settings.silence.thresholdDB, format: .number)
                TextField("Minimum silence (seconds)", value: $model.settings.silence.minimumDuration, format: .number)
                TextField("Truncate to (seconds)", value: $model.settings.silence.retainedDuration, format: .number)
                Toggle("Beginning", isOn: $model.settings.silence.beginning)
                Toggle("Middle", isOn: $model.settings.silence.middle)
                Toggle("End", isOn: $model.settings.silence.end)
                Text("Applied after leveling, only in ‘Level and truncate silence’ mode. Channels stay synchronized.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Restore defaults") { model.settings.silence = SilenceSettings() }
            }
        }
        .formStyle(.grouped).padding().frame(width: 440)
        .disabled(model.busy)
    }
}
