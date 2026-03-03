import AppKit
import SwiftUI
import UniformTypeIdentifiers

private struct NewProjectInput: Equatable {
    var name: String = "Untitled"
    var tempoBpm: Double = 120.0
    var sampleRate: Int = 48_000
}

private struct ArrangementClip: Decodable, Identifiable {
    let id: String
    let kind: String
    let startSamples: UInt64
    let durationSamples: UInt64
    let source: String

    private enum CodingKeys: String, CodingKey {
        case id
        case kind
        case startSamples = "start_samples"
        case durationSamples = "duration_samples"
        case source
    }
}

private struct ArrangementTrack: Decodable, Identifiable {
    let id: String
    let name: String
    let kind: String
    let clips: [ArrangementClip]
}

private struct ArrangementProjectSnapshot: Decodable {
    let tracks: [ArrangementTrack]
}

private struct NewProjectSheetView: View {
    @State var draft: NewProjectInput
    let standardSampleRates: [Int]
    let onCancel: () -> Void
    let onCreate: (NewProjectInput) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Project")
                .font(.title2.weight(.semibold))

            VStack(alignment: .leading, spacing: 10) {
                Text("Name")
                    .font(.subheadline.weight(.medium))
                TextField("Project name", text: $draft.name)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tempo")
                            .font(.subheadline.weight(.medium))
                        Stepper(value: $draft.tempoBpm, in: 40.0 ... 240.0, step: 0.5) {
                            Text("\(draft.tempoBpm, specifier: "%.1f") BPM")
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Sample Rate")
                            .font(.subheadline.weight(.medium))
                        Picker("Sample Rate", selection: $draft.sampleRate) {
                            ForEach(standardSampleRates, id: \.self) { rate in
                                Text("\(rate) Hz").tag(rate)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(width: 170)
                    }
                }
            }

            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                Button("Create") {
                    onCreate(draft)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(minWidth: 460)
    }
}

private struct ChromeButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                ZStack {
                    if configuration.isPressed {
                        Color.white.opacity(0.05)
                    } else {
                        LinearGradient(
                            colors: [Color.white.opacity(0.12), Color.white.opacity(0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color.black.opacity(0.3), lineWidth: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                    .padding(0.5)
            )
            .foregroundStyle(.white.opacity(0.9))
            .shadow(color: .black.opacity(0.2), radius: 1, y: 1)
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var appSession: AppSession

    @State private var bridge = EngineBridge()
    @State private var bridgeEvent: String = "No event yet"
    @State private var session = ProjectSessionState.initial
    @State private var projectReady = false

    @State private var showingNewProjectSheet = false
    @State private var newProjectInput = NewProjectInput()
    @State private var arrangementTracks: [ArrangementTrack] = []

    private let projectStore = ProjectFileStore()
    private let autosaveIntervalSeconds: TimeInterval = 10
    private let projectPackageType = UTType(filenameExtension: "dawproj")
    private let standardSampleRates = [44_100, 48_000, 88_200, 96_000, 192_000]

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider().overlay(Color.white.opacity(0.08))

            HStack(spacing: 0) {
                trackSidebar
                Divider().overlay(Color.white.opacity(0.08))
                arrangerCenter
                Divider().overlay(Color.white.opacity(0.08))
                inspectorPane
            }

            Divider().overlay(Color.white.opacity(0.08))
            bottomEditor
        }
        .background(Color(red: 0.14, green: 0.14, blue: 0.14))
        .foregroundStyle(.white)
        .frame(minWidth: 1180, minHeight: 760)
        .task {
            while !Task.isCancelled {
                if showingNewProjectSheet {
                    try? await Task.sleep(nanoseconds: 50_000_000)
                    continue
                }
                if store.state.transportMode == .playing {
                    bridge.tick(samples: 128)
                }
                pumpEvents(maxEvents: 64)
                autosaveIfNeeded()
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
        }
        .onAppear {
            consumePendingProjectIfAny()
        }
        .onChange(of: appSession.pendingProject != nil) { _ in
            consumePendingProjectIfAny()
        }
        .onReceive(NotificationCenter.default.publisher(for: .dawNewProject)) { _ in
            openNewProjectSheet()
        }
        .onReceive(NotificationCenter.default.publisher(for: .dawOpenProject)) { _ in
            openProjectWithPanel()
        }
        .onReceive(NotificationCenter.default.publisher(for: .dawSaveProject)) { _ in
            saveProject()
        }
        .onReceive(NotificationCenter.default.publisher(for: .dawSaveProjectAs)) { _ in
            saveProjectAs()
        }
        .onReceive(NotificationCenter.default.publisher(for: .dawDevReloadEngine)) { _ in
            _ = bridge.reload()
            bridgeEvent = "Reloaded (\(bridge.modeDescription))"
        }
        .onReceive(NotificationCenter.default.publisher(for: .dawDevLoadDemoProject)) { _ in
            loadDemoProject()
        }
        .onReceive(NotificationCenter.default.publisher(for: .dawDevRefreshArrangement)) { _ in
            refreshArrangementFromEngine()
        }
        .onReceive(NotificationCenter.default.publisher(for: .dawDevTickEngine)) { _ in
            bridge.tick(samples: 128)
            pumpEvents(maxEvents: 64)
        }
        .sheet(isPresented: $showingNewProjectSheet) {
            NewProjectSheetView(
                draft: newProjectInput,
                standardSampleRates: standardSampleRates,
                onCancel: { showingNewProjectSheet = false },
                onCreate: { input in
                    createNewProject(input: input)
                    showingNewProjectSheet = false
                }
            )
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Text("Studio")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.8))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 6))

            Spacer(minLength: 10)

            HStack(spacing: 4) {
                Button {
                    _ = bridge.send(.stop)
                    store.send(.stop)
                    bridge.processControl()
                    pumpEvents(maxEvents: 64)
                } label: {
                    Image(systemName: "square.fill")
                        .font(.system(size: 10))
                        .frame(width: 24, height: 24)
                }
                
                Button {
                    _ = bridge.send(.play)
                    store.send(.play)
                    bridge.processControl()
                    pumpEvents(maxEvents: 64)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 12))
                        .frame(width: 24, height: 24)
                }
                .foregroundStyle(store.state.transportMode == .playing ? Color.green : .white)

                Button {
                    // Record placeholder
                } label: {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 10))
                        .frame(width: 24, height: 24)
                        .foregroundStyle(Color.red.opacity(0.8))
                }
            }

            Spacer(minLength: 12)

            HStack(spacing: 16) {
                VStack(alignment: .center, spacing: 0) {
                    Text("BAR")
                        .font(.system(size: 7, weight: .black))
                        .foregroundStyle(Color.cyan.opacity(0.5))
                    Text("\(max(1, Int(store.state.samplePosition / 48_000) + 1))")
                        .font(.system(size: 20, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.cyan)
                }
                VStack(alignment: .center, spacing: 0) {
                    Text("BEAT")
                        .font(.system(size: 7, weight: .black))
                        .foregroundStyle(Color.cyan.opacity(0.5))
                    Text("1")
                        .font(.system(size: 20, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.cyan)
                }
                VStack(alignment: .center, spacing: 0) {
                    Text("DIV")
                        .font(.system(size: 7, weight: .black))
                        .foregroundStyle(Color.cyan.opacity(0.5))
                    Text("1")
                        .font(.system(size: 20, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.cyan)
                }
                VStack(alignment: .center, spacing: 0) {
                    Text("TICK")
                        .font(.system(size: 7, weight: .black))
                        .foregroundStyle(Color.cyan.opacity(0.5))
                    Text("001")
                        .font(.system(size: 20, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.cyan)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.black.opacity(0.5))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.1), lineWidth: 1))
            )

            VStack(alignment: .trailing, spacing: 2) {
                Text(store.state.projectName)
                    .font(.subheadline.weight(.semibold))
                Text(session.saveStatusText)
                    .font(.caption)
                    .foregroundStyle(session.isDirty ? Color.orange : Color.white.opacity(0.7))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            LinearGradient(
                colors: [Color(white: 0.25), Color(white: 0.18)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .buttonStyle(ChromeButtonStyle())
    }

    private var trackSidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tracks")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.92))

            HStack(spacing: 8) {
                Button("+ Audio") { createTrack(kind: .audio) }
                Button("+ MIDI") { createTrack(kind: .midi) }
            }
            .buttonStyle(ChromeButtonStyle())
            .disabled(!projectReady)

            if !projectReady {
                Text("No project loaded")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(arrangementTracks) { track in
                        HStack(spacing: 8) {
                            Text(track.name)
                                .font(.system(size: 11, weight: .semibold))
                                .lineLimit(1)
                                .foregroundStyle(.white.opacity(0.9))
                            Spacer()
                            HStack(spacing: 2) {
                                trackMiniButton("M", isActive: false, activeColor: .orange)
                                trackMiniButton("S", isActive: false, activeColor: .yellow)
                                trackMiniButton("R", isActive: false, activeColor: .red)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            LinearGradient(
                                colors: [Color.white.opacity(0.08), Color.white.opacity(0.04)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black.opacity(0.2), lineWidth: 1))
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 260)
        .background(Color(white: 0.2))
    }

    private var arrangerCenter: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Arrangement")
                    .font(.headline)
                Spacer()
                Button("Refresh") { refreshArrangementFromEngine() }
                    .buttonStyle(ChromeButtonStyle())
                    .disabled(!projectReady)
            }
            arrangerRuler

            if !projectReady {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Open or create a project from Launcher")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                    Text("Studio controls activate after project load")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else if arrangementTracks.isEmpty {
                Text("No tracks yet")
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                ScrollView([.vertical, .horizontal]) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(arrangementTracks) { track in
                            HStack(alignment: .top, spacing: 8) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(track.name)
                                        .font(.caption.weight(.semibold))
                                    HStack(spacing: 6) {
                                        Button("Rename") { renameTrack(track.id, to: "\(track.name) *") }
                                        Button("+ Clip") { addClip(to: track.id, kind: track.kind == "midi" ? .midi : .audio) }
                                        Button("Delete") { deleteTrack(track.id) }
                                    }
                                    .buttonStyle(ChromeButtonStyle())
                                }
                                .frame(width: 180, alignment: .leading)

                                VStack(alignment: .leading, spacing: 6) {
                                    if track.clips.isEmpty {
                                        Text("No clips")
                                            .font(.caption)
                                            .foregroundStyle(.white.opacity(0.6))
                                    } else {
                                        ForEach(track.clips) { clip in
                                            HStack(spacing: 8) {
                                                ZStack(alignment: .leading) {
                                                    RoundedRectangle(cornerRadius: 4)
                                                        .fill(
                                                            LinearGradient(
                                                                colors: [colorForTrack(track.kind).opacity(0.9), colorForTrack(track.kind).opacity(0.7)],
                                                                startPoint: .top,
                                                                endPoint: .bottom
                                                            )
                                                        )
                                                        .frame(width: clipWidth(clip), height: 32)
                                                        .overlay(
                                                            RoundedRectangle(cornerRadius: 4)
                                                                .stroke(Color.black.opacity(0.3), lineWidth: 1)
                                                        )
                                                        .overlay(
                                                            RoundedRectangle(cornerRadius: 4)
                                                                .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                                                                .padding(0.5)
                                                        )
                                                    
                                                    Text(clip.id)
                                                        .font(.system(size: 10, weight: .bold))
                                                        .foregroundStyle(.black.opacity(0.6))
                                                        .padding(.horizontal, 6)
                                                }

                                                HStack(spacing: 4) {
                                                    Button { moveClip(trackID: track.id, clipID: clip.id, startSamples: clip.startSamples + 48_000) } label: { Image(systemName: "arrow.right") }
                                                    Button { trimClip(trackID: track.id, clipID: clip.id, durationSamples: 24_000) } label: { Image(systemName: "scissors") }
                                                    Button { deleteClip(trackID: track.id, clipID: clip.id) } label: { Image(systemName: "trash") }
                                                }
                                                .buttonStyle(ChromeButtonStyle())
                                            }
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(8)
                            .background(Color.black.opacity(0.2))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding(12)
    }

    private var inspectorPane: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Inspector")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white.opacity(0.8))
            
            VStack(spacing: 1) {
                inspectorSlot("Channel EQ")
                inspectorSlot("Compressor")
                inspectorSlot("Space Designer", color: .blue)
                inspectorSlot("Delay Designer", color: .blue)
                inspectorSlot(nil)
                inspectorSlot(nil)
            }
            .background(Color.black.opacity(0.2))
            .clipShape(RoundedRectangle(cornerRadius: 4))

            VStack(alignment: .leading, spacing: 6) {
                Text("Engine Status")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.5))
                
                Text(bridgeEvent)
                    .font(.system(size: 9, design: .monospaced))
                    .lineLimit(4)
                    .foregroundStyle(.cyan.opacity(0.8))
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(Color.black.opacity(0.4))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .padding(.top, 12)

            Spacer()
        }
        .padding(12)
        .frame(width: 250)
        .background(Color(white: 0.18))
    }

    @ViewBuilder
    private func inspectorSlot(_ title: String?, color: Color = .cyan) -> some View {
        HStack {
            if let title {
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(color.opacity(0.9))
            } else {
                Spacer()
            }
        }
        .frame(height: 18)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
        .background(title != nil ? color.opacity(0.12) : Color.white.opacity(0.03))
        .overlay(Rectangle().stroke(Color.black.opacity(0.2), lineWidth: 0.5))
    }

    private var bottomEditor: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Piano Roll")
                    .font(.system(size: 13, weight: .bold))
                Spacer()
                HStack(spacing: 8) {
                    Text("Snap: Smart")
                    Text("Drag: Overlap")
                }
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.6))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.03))

            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    // Piano keys gutter
                    VStack(spacing: 1) {
                        ForEach(0..<24, id: \.self) { _ in
                            Rectangle()
                                .fill(Color(white: 0.25))
                                .frame(width: 40, height: 12)
                                .overlay(Rectangle().stroke(Color.black.opacity(0.3), lineWidth: 0.5))
                        }
                    }
                    
                    // Grid
                    VStack(spacing: 1) {
                        ForEach(0..<24, id: \.self) { i in
                            HStack(spacing: 1) {
                                ForEach(0..<32, id: \.self) { j in
                                    Rectangle()
                                        .fill(i % 2 == 0 ? Color.black.opacity(0.1) : Color.black.opacity(0.15))
                                        .frame(width: 30, height: 12)
                                }
                            }
                        }
                    }
                    .padding(.leading, 41)
                }
            }
        }
        .frame(height: 220)
        .background(Color(white: 0.16))
    }

    private var arrangerRuler: some View {
        HStack(spacing: 0) {
            ForEach(1...32, id: \.self) { bar in
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .bottom, spacing: 0) {
                        Text("\(bar)")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.8))
                            .padding(.leading, 2)
                        Spacer()
                    }
                    .frame(height: 12)
                    
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(Color.white.opacity(0.3))
                            .frame(width: 1, height: 8)
                        ForEach(0..<3) { _ in
                            Spacer()
                            Rectangle()
                                .fill(Color.white.opacity(0.15))
                                .frame(width: 1, height: 4)
                        }
                        Spacer()
                    }
                }
                .frame(width: 60)
            }
        }
        .background(Color.black.opacity(0.3))
        .border(Color.white.opacity(0.05), width: 0.5)
    }

    @ViewBuilder
    private func trackMiniButton(_ label: String, isActive: Bool, activeColor: Color) -> some View {
        Text(label)
            .font(.system(size: 9, weight: .black))
            .foregroundStyle(isActive ? .black : .white.opacity(0.5))
            .frame(width: 18, height: 18)
            .background(
                ZStack {
                    if isActive {
                        activeColor
                    } else {
                        LinearGradient(
                            colors: [Color.white.opacity(0.1), Color.black.opacity(0.2)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                }
            )
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.black.opacity(0.4), lineWidth: 0.5))
            .overlay(Circle().stroke(Color.white.opacity(0.1), lineWidth: 0.5).padding(0.5))
    }

    private func clipWidth(_ clip: ArrangementClip) -> CGFloat {
        let width = max(80, min(420, CGFloat(clip.durationSamples) / 240))
        return width
    }

    private func colorForTrack(_ kind: String) -> Color {
        switch kind {
        case "midi":
            return Color.green.opacity(0.85)
        case "audio":
            return Color.blue.opacity(0.8)
        default:
            return Color.purple.opacity(0.75)
        }
    }

    private func loadDemoProject() {
        let demo = """
        {
          "format_version": 1,
          "name": "Demo Song",
          "sample_rate": 48000,
          "tempo_bpm": 124.0,
          "tracks": [],
          "buses": [],
          "routes": []
        }
        """
        let ok = bridge.importProject(json: demo)
        if ok {
            store.send(.setProjectName("Demo Song"))
            session.markDirty()
            projectReady = true
            refreshArrangementFromEngine()
            bridgeEvent = "Loaded demo project"
        } else {
            projectReady = false
            bridgeEvent = "Failed loading demo project"
        }
    }

    private func createNewProject(input: NewProjectInput) {
        let template = ProjectTemplate(name: input.name, sampleRate: input.sampleRate, tempoBpm: input.tempoBpm)
        let json = template.makeProjectJSON()

        guard bridge.importProject(json: json) else {
            bridgeEvent = "Create failed: engine rejected project"
            return
        }

        let resolvedName = input.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled" : input.name
        store.send(.setProjectName(resolvedName))
        session = ProjectSessionState.initial
        session.markDirty()
        projectReady = true
        refreshArrangementFromEngine()
        bridgeEvent = "Created new project: \(resolvedName)"
    }

    private func openNewProjectSheet() {
        newProjectInput = NewProjectInput(
            name: store.state.projectName.isEmpty ? "Untitled" : store.state.projectName,
            tempoBpm: 120.0,
            sampleRate: 48_000
        )
        showingNewProjectSheet = true
    }

    private func pumpEvents(maxEvents: Int) {
        var processed = 0
        while processed < maxEvents {
            guard let event = bridge.popEvent() else { break }
            processed += 1

            switch event {
            case let .transportUpdate(samplePosition, playing):
                store.send(.transportSynced(samplePosition: samplePosition, playing: playing))
                bridgeEvent = "transport_update pos=\(samplePosition) playing=\(playing)"
            case .xrun:
                bridgeEvent = "x_run"
            case let .commandRejected(reason):
                if reason.contains("no project loaded") {
                    projectReady = false
                }
                bridgeEvent = "command_rejected: \(reason)"
            case let .pluginCrash(pluginID, reason):
                bridgeEvent = "plugin_crash \(pluginID): \(reason)"
            case let .projectUpdated(projectJSON):
                applyProjectSnapshot(from: projectJSON)
                bridgeEvent = "project_updated"
            case let .unknown(rawJSON):
                bridgeEvent = "unknown: \(rawJSON)"
            }
        }
    }

    private func autosaveIfNeeded() {
        guard session.isDirty, let url = session.activeProjectURL else { return }
        guard let lastSaved = session.lastSavedAt else {
            saveProject(to: url, autosave: true)
            return
        }
        if Date().timeIntervalSince(lastSaved) >= autosaveIntervalSeconds {
            saveProject(to: url, autosave: true)
        }
    }

    private func saveProject() {
        if let url = session.activeProjectURL {
            saveProject(to: url, autosave: false)
            return
        }
        saveProjectAs()
    }

    private func saveProjectAs() {
        guard let url = presentSavePanel() else { return }
        saveProject(to: url, autosave: false)
    }

    private func saveProject(to url: URL, autosave: Bool) {
        guard let json = bridge.exportProjectJSON() else {
            bridgeEvent = "Cannot save: no project loaded"
            return
        }
        do {
            try projectStore.saveProjectJSON(json, to: url)
            session.markSaved(to: url)
            if !autosave {
                bridgeEvent = "Saved: \(url.lastPathComponent)"
            }
        } catch {
            bridgeEvent = "Save failed: \(error.localizedDescription)"
        }
    }

    private func openProjectWithPanel() {
        guard let url = presentOpenPanel() else { return }
        do {
            let json = try projectStore.loadProjectJSON(from: url)
            guard bridge.importProject(json: json) else {
                bridgeEvent = "Load failed: engine rejected project"
                return
            }
            if let name = parseProjectName(from: json) {
                store.send(.setProjectName(name))
            }
            session.markLoaded(from: url)
            projectReady = true
            applyProjectSnapshot(from: json)
            bridgeEvent = "Loaded: \(url.lastPathComponent)"
        } catch {
            projectReady = false
            bridgeEvent = "Load failed: \(error.localizedDescription)"
        }
    }

    private func presentOpenPanel() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.title = "Open DAW Project"
        panel.prompt = "Open"
        panel.allowsOtherFileTypes = true
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        if url.pathExtension == "dawproj" {
            return url
        }
        bridgeEvent = "Please choose a .dawproj package"
        return nil
    }

    private func presentSavePanel() -> URL? {
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.title = "Save DAW Project"
        panel.prompt = "Save"
        panel.nameFieldStringValue = "\(store.state.projectName).dawproj"
        if let projectPackageType {
            panel.allowedContentTypes = [projectPackageType]
        }
        guard panel.runModal() == .OK, var url = panel.url else { return nil }
        if url.pathExtension != "dawproj" {
            url = url.appendingPathExtension("dawproj")
        }
        return url
    }

    private func parseProjectName(from json: String) -> String? {
        struct Header: Decodable { let name: String }
        guard let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Header.self, from: data).name
    }

    private func refreshArrangementFromEngine() {
        guard let json = bridge.exportProjectJSON() else {
            projectReady = false
            arrangementTracks = []
            return
        }
        projectReady = true
        applyProjectSnapshot(from: json)
    }

    private func applyProjectSnapshot(from json: String) {
        guard let data = json.data(using: .utf8),
              let snapshot = try? JSONDecoder().decode(ArrangementProjectSnapshot.self, from: data)
        else { return }
        arrangementTracks = snapshot.tracks
    }

    private func consumePendingProjectIfAny() {
        guard let pending = appSession.consumePendingProject() else {
            refreshArrangementFromEngine()
            return
        }
        guard bridge.importProject(json: pending.json) else {
            projectReady = false
            bridgeEvent = "Studio load failed: engine rejected project"
            return
        }

        store.send(.setProjectName(pending.name))
        if let pendingURL = pending.url {
            session.markLoaded(from: pendingURL)
        } else {
            session = ProjectSessionState.initial
            session.markDirty()
        }
        projectReady = true
        applyProjectSnapshot(from: pending.json)
        bridgeEvent = "Studio loaded: \(pending.name)"
    }

    private func createTrack(kind: EngineTrackKind) {
        guard prepareProjectForMutation() else { return }
        let id = "track-\(UUID().uuidString.prefix(8))"
        let name = kind == .midi ? "MIDI Track" : "Audio Track"
        guard bridge.send(.createTrack(trackID: id, name: name, kind: kind)) else { return }
        bridge.processControl()
        pumpEvents(maxEvents: 64)
        session.markDirty()
    }

    private func renameTrack(_ trackID: String, to name: String) {
        guard prepareProjectForMutation() else { return }
        guard bridge.send(.renameTrack(trackID: trackID, name: name)) else { return }
        bridge.processControl()
        pumpEvents(maxEvents: 64)
        session.markDirty()
    }

    private func deleteTrack(_ trackID: String) {
        guard prepareProjectForMutation() else { return }
        guard bridge.send(.deleteTrack(trackID: trackID)) else { return }
        bridge.processControl()
        pumpEvents(maxEvents: 64)
        session.markDirty()
    }

    private func addClip(to trackID: String, kind: EngineClipKind) {
        guard prepareProjectForMutation() else { return }
        let clip = EngineClipPayload(
            id: "clip-\(UUID().uuidString.prefix(8))",
            kind: kind,
            startSamples: 0,
            durationSamples: 48_000,
            source: kind == .midi ? "midi://new-clip" : "media/new-audio.wav"
        )
        guard bridge.send(.insertClip(trackID: trackID, clip: clip)) else { return }
        bridge.processControl()
        pumpEvents(maxEvents: 64)
        session.markDirty()
    }

    private func moveClip(trackID: String, clipID: String, startSamples: UInt64) {
        guard prepareProjectForMutation() else { return }
        guard bridge.send(.moveClip(trackID: trackID, clipID: clipID, startSamples: startSamples)) else { return }
        bridge.processControl()
        pumpEvents(maxEvents: 64)
        session.markDirty()
    }

    private func trimClip(trackID: String, clipID: String, durationSamples: UInt64) {
        guard prepareProjectForMutation() else { return }
        guard bridge.send(.trimClip(trackID: trackID, clipID: clipID, durationSamples: durationSamples)) else { return }
        bridge.processControl()
        pumpEvents(maxEvents: 64)
        session.markDirty()
    }

    private func deleteClip(trackID: String, clipID: String) {
        guard prepareProjectForMutation() else { return }
        guard bridge.send(.deleteClip(trackID: trackID, clipID: clipID)) else { return }
        bridge.processControl()
        pumpEvents(maxEvents: 64)
        session.markDirty()
    }

    private func prepareProjectForMutation() -> Bool {
        let baselineJSON: String
        if let exported = bridge.exportProjectJSON() {
            baselineJSON = exported
        } else {
            let fallbackTemplate = ProjectTemplate(
                name: store.state.projectName.isEmpty ? "Untitled" : store.state.projectName,
                sampleRate: 48_000,
                tempoBpm: 120.0
            )
            baselineJSON = fallbackTemplate.makeProjectJSON()
        }

        guard bridge.importProject(json: baselineJSON) else {
            bridgeEvent = "Cannot edit: failed to prepare project state"
            return false
        }

        if arrangementTracks.isEmpty {
            applyProjectSnapshot(from: baselineJSON)
        }
        if session.lastSavedAt == nil {
            session.markDirty()
        }
        return true
    }
}
