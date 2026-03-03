import AppKit
import SwiftUI
import UniformTypeIdentifiers

private struct LauncherNewProjectInput {
    var name: String = "Untitled"
    var tempoBpm: Double = 120.0
    var sampleRate: Int = 48_000
}

struct LauncherView: View {
    @EnvironmentObject private var appSession: AppSession
    @Environment(\.openWindow) private var openWindow

    @State private var showingNewProjectSheet = false
    @State private var newProjectInput = LauncherNewProjectInput()
    @State private var status = ""

    private let standardSampleRates = [44_100, 48_000, 88_200, 96_000, 192_000]
    private let projectStore = ProjectFileStore()
    private let projectPackageType = UTType(filenameExtension: "dawproj")

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("DAW Launcher")
                .font(.system(size: 34, weight: .bold, design: .rounded))

            Text("Create or open a project to start in Studio view.")
                .foregroundStyle(.secondary)

            HStack {
                Button("New Project…") {
                    showingNewProjectSheet = true
                }
                Button("Open Project…") {
                    openProject()
                }
            }

            if !status.isEmpty {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(24)
        .frame(minWidth: 520, minHeight: 260)
        .sheet(isPresented: $showingNewProjectSheet) {
            VStack(alignment: .leading, spacing: 14) {
                Text("New Project")
                    .font(.title2.weight(.semibold))

                TextField("Project name", text: $newProjectInput.name)
                    .textFieldStyle(.roundedBorder)

                Stepper(value: $newProjectInput.tempoBpm, in: 40.0 ... 240.0, step: 0.5) {
                    Text("Tempo: \(newProjectInput.tempoBpm, specifier: "%.1f") BPM")
                }

                Picker("Sample Rate", selection: $newProjectInput.sampleRate) {
                    ForEach(standardSampleRates, id: \.self) { rate in
                        Text("\(rate) Hz").tag(rate)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 170)

                HStack {
                    Spacer()
                    Button("Cancel") { showingNewProjectSheet = false }
                    Button("Create") {
                        createProject()
                        showingNewProjectSheet = false
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(20)
            .frame(minWidth: 420)
        }
    }

    private func createProject() {
        let template = ProjectTemplate(
            name: newProjectInput.name,
            sampleRate: newProjectInput.sampleRate,
            tempoBpm: newProjectInput.tempoBpm
        )
        let json = template.makeProjectJSON()
        let resolvedName = newProjectInput.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Untitled"
            : newProjectInput.name

        appSession.queueProject(.init(name: resolvedName, json: json, url: nil))
        openWindow(id: "studio")
        status = "Opened Studio with new project: \(resolvedName)"
    }

    private func openProject() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.title = "Open DAW Project"
        panel.prompt = "Open"
        panel.allowsOtherFileTypes = true
        if let projectPackageType {
            panel.allowedContentTypes = [projectPackageType]
        }

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard url.pathExtension == "dawproj" else {
            status = "Please choose a .dawproj package"
            return
        }

        do {
            let json = try projectStore.loadProjectJSON(from: url)
            let name = parseProjectName(from: json) ?? url.deletingPathExtension().lastPathComponent
            appSession.queueProject(.init(name: name, json: json, url: url))
            openWindow(id: "studio")
            status = "Opened Studio with: \(url.lastPathComponent)"
        } catch {
            status = "Open failed: \(error.localizedDescription)"
        }
    }

    private func parseProjectName(from json: String) -> String? {
        struct Header: Decodable { let name: String }
        guard let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Header.self, from: data).name
    }
}
