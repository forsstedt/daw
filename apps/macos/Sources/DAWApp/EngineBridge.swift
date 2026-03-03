import Darwin
import Foundation

enum BridgeEvent: Equatable {
    case transportUpdate(samplePosition: UInt64, playing: Bool)
    case xrun
    case commandRejected(reason: String)
    case pluginCrash(pluginID: String, reason: String)
    case projectUpdated(projectJSON: String)
    case unknown(rawJSON: String)
}

enum EngineTrackKind: String, Encodable {
    case audio
    case midi
    case aux
}

enum EngineClipKind: String, Encodable {
    case audio
    case midi
}

struct EngineClipPayload: Encodable {
    let id: String
    let kind: EngineClipKind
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

private struct CreateTrackPayload: Encodable {
    let trackID: String
    let name: String
    let kind: EngineTrackKind

    private enum CodingKeys: String, CodingKey {
        case trackID = "track_id"
        case name
        case kind
    }
}

private struct RenameTrackPayload: Encodable {
    let trackID: String
    let name: String

    private enum CodingKeys: String, CodingKey {
        case trackID = "track_id"
        case name
    }
}

private struct DeleteTrackPayload: Encodable {
    let trackID: String

    private enum CodingKeys: String, CodingKey {
        case trackID = "track_id"
    }
}

private struct InsertClipPayload: Encodable {
    let trackID: String
    let clip: EngineClipPayload

    private enum CodingKeys: String, CodingKey {
        case trackID = "track_id"
        case clip
    }
}

private struct MoveClipPayload: Encodable {
    let trackID: String
    let clipID: String
    let startSamples: UInt64

    private enum CodingKeys: String, CodingKey {
        case trackID = "track_id"
        case clipID = "clip_id"
        case startSamples = "start_samples"
    }
}

private struct TrimClipPayload: Encodable {
    let trackID: String
    let clipID: String
    let durationSamples: UInt64

    private enum CodingKeys: String, CodingKey {
        case trackID = "track_id"
        case clipID = "clip_id"
        case durationSamples = "duration_samples"
    }
}

private struct DeleteClipPayload: Encodable {
    let trackID: String
    let clipID: String

    private enum CodingKeys: String, CodingKey {
        case trackID = "track_id"
        case clipID = "clip_id"
    }
}

enum EngineCommand: Encodable {
    case play
    case stop
    case seekSamples(UInt64)
    case setTempo(Double)
    case createTrack(trackID: String, name: String, kind: EngineTrackKind)
    case renameTrack(trackID: String, name: String)
    case deleteTrack(trackID: String)
    case insertClip(trackID: String, clip: EngineClipPayload)
    case moveClip(trackID: String, clipID: String, startSamples: UInt64)
    case trimClip(trackID: String, clipID: String, durationSamples: UInt64)
    case deleteClip(trackID: String, clipID: String)

    private enum CodingKeys: String, CodingKey {
        case type
        case payload
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .play:
            try container.encode("play", forKey: .type)
        case .stop:
            try container.encode("stop", forKey: .type)
        case let .seekSamples(position):
            try container.encode("seek_samples", forKey: .type)
            try container.encode(position, forKey: .payload)
        case let .setTempo(bpm):
            try container.encode("set_tempo", forKey: .type)
            try container.encode(bpm, forKey: .payload)
        case let .createTrack(trackID, name, kind):
            try container.encode("create_track", forKey: .type)
            try container.encode(CreateTrackPayload(trackID: trackID, name: name, kind: kind), forKey: .payload)
        case let .renameTrack(trackID, name):
            try container.encode("rename_track", forKey: .type)
            try container.encode(RenameTrackPayload(trackID: trackID, name: name), forKey: .payload)
        case let .deleteTrack(trackID):
            try container.encode("delete_track", forKey: .type)
            try container.encode(DeleteTrackPayload(trackID: trackID), forKey: .payload)
        case let .insertClip(trackID, clip):
            try container.encode("insert_clip", forKey: .type)
            try container.encode(InsertClipPayload(trackID: trackID, clip: clip), forKey: .payload)
        case let .moveClip(trackID, clipID, startSamples):
            try container.encode("move_clip", forKey: .type)
            try container.encode(
                MoveClipPayload(trackID: trackID, clipID: clipID, startSamples: startSamples),
                forKey: .payload
            )
        case let .trimClip(trackID, clipID, durationSamples):
            try container.encode("trim_clip", forKey: .type)
            try container.encode(
                TrimClipPayload(trackID: trackID, clipID: clipID, durationSamples: durationSamples),
                forKey: .payload
            )
        case let .deleteClip(trackID, clipID):
            try container.encode("delete_clip", forKey: .type)
            try container.encode(DeleteClipPayload(trackID: trackID, clipID: clipID), forKey: .payload)
        }
    }
}

private struct EngineEventEnvelope: Decodable {
    struct TransportPayload: Decodable {
        let samplePosition: UInt64
        let ppqPosition: Double?
        let playing: Bool

        private enum CodingKeys: String, CodingKey {
            case samplePosition = "sample_position"
            case ppqPosition = "ppq_position"
            case playing
        }
    }

    struct PluginCrashPayload: Decodable {
        let pluginID: String
        let reason: String

        private enum CodingKeys: String, CodingKey {
            case pluginID = "plugin_id"
            case reason
        }
    }

    struct CommandRejectedPayload: Decodable {
        let reason: String
    }

    struct ProjectUpdatedPayload: Decodable {
        let projectJSON: String

        private enum CodingKeys: String, CodingKey {
            case projectJSON = "project_json"
        }
    }

    let type: String
    let transportPayload: TransportPayload?
    let pluginCrashPayload: PluginCrashPayload?
    let commandRejectedPayload: CommandRejectedPayload?
    let projectUpdatedPayload: ProjectUpdatedPayload?

    private enum CodingKeys: String, CodingKey {
        case type
        case payload
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(String.self, forKey: .type)

        switch type {
        case "transport_update":
            transportPayload = try container.decodeIfPresent(TransportPayload.self, forKey: .payload)
            pluginCrashPayload = nil
            commandRejectedPayload = nil
            projectUpdatedPayload = nil
        case "plugin_crash":
            transportPayload = nil
            pluginCrashPayload = try container.decodeIfPresent(PluginCrashPayload.self, forKey: .payload)
            commandRejectedPayload = nil
            projectUpdatedPayload = nil
        case "command_rejected":
            transportPayload = nil
            pluginCrashPayload = nil
            commandRejectedPayload = try container.decodeIfPresent(CommandRejectedPayload.self, forKey: .payload)
            projectUpdatedPayload = nil
        case "project_updated":
            transportPayload = nil
            pluginCrashPayload = nil
            commandRejectedPayload = nil
            projectUpdatedPayload = try container.decodeIfPresent(ProjectUpdatedPayload.self, forKey: .payload)
        default:
            transportPayload = nil
            pluginCrashPayload = nil
            commandRejectedPayload = nil
            projectUpdatedPayload = nil
        }
    }
}

final class EngineBridge {
    private typealias CreateFn = @convention(c) (UInt32, UInt32, UInt16, UInt16) -> UnsafeMutableRawPointer?
    private typealias DestroyFn = @convention(c) (UnsafeMutableRawPointer?) -> Void
    private typealias SendCommandFn = @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>?) -> Bool
    private typealias ProcessControlFn = @convention(c) (UnsafeMutableRawPointer?) -> Bool
    private typealias TickFn = @convention(c) (UnsafeMutableRawPointer?, UInt64) -> Bool
    private typealias PopEventFn = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<CChar>?, Int) -> Int
    private typealias ImportProjectFn = @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>?) -> Bool
    private typealias ExportProjectFn = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<CChar>?, Int) -> Int

    private struct NativeAPI {
        let image: UnsafeMutableRawPointer
        let create: CreateFn
        let destroy: DestroyFn
        let sendCommand: SendCommandFn
        let processControl: ProcessControlFn
        let tick: TickFn
        let popEvent: PopEventFn
        let importProject: ImportProjectFn
        let exportProject: ExportProjectFn
    }

    private var native: NativeAPI?
    private var handle: UnsafeMutableRawPointer?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    // Deterministic fallback so tests can run without local dylib wiring.
    private var fallbackSamplePosition: UInt64 = 0
    private var fallbackPlaying = false
    private var commandedPlaying = false
    private var fallbackProjectJSON: String?

    var isUsingNativeFFI: Bool { native != nil && handle != nil }
    var modeDescription: String { isUsingNativeFFI ? "Native FFI" : "Fallback" }

    init(sampleRate: UInt32 = 48_000, bufferSize: UInt32 = 128) {
        _ = initialize(sampleRate: sampleRate, bufferSize: bufferSize)
    }

    deinit {
        teardownNative()
    }

    @discardableResult
    func send(_ command: EngineCommand) -> Bool {
        let json: String
        do {
            let data = try encoder.encode(command)
            guard let string = String(data: data, encoding: .utf8) else {
                return false
            }
            json = string
        } catch {
            return false
        }
        return sendCommand(json: json)
    }

    @discardableResult
    func sendCommand(json: String) -> Bool {
        if json.contains("\"play\"") {
            commandedPlaying = true
        } else if json.contains("\"stop\"") {
            commandedPlaying = false
        }

        if let api = native {
            return json.withCString { cstr in
                api.sendCommand(handle, cstr)
            }
        }

        if json.contains("\"play\"") {
            fallbackPlaying = true
        } else if json.contains("\"stop\"") {
            fallbackPlaying = false
        }
        return true
    }

    func processControl() {
        if let api = native {
            _ = api.processControl(handle)
        }
    }

    func tick(samples: UInt64) {
        if let api = native {
            _ = api.tick(handle, samples)
            return
        }

        if fallbackPlaying {
            fallbackSamplePosition += samples
        }
    }

    func popEvent() -> BridgeEvent? {
        guard let json = popEventJSON() else { return nil }
        guard let data = json.data(using: .utf8) else {
            return .unknown(rawJSON: json)
        }
        guard let envelope = try? decoder.decode(EngineEventEnvelope.self, from: data) else {
            return .unknown(rawJSON: json)
        }

        switch envelope.type {
        case "transport_update":
            if let payload = envelope.transportPayload {
                return .transportUpdate(samplePosition: payload.samplePosition, playing: payload.playing)
            }
        case "x_run":
            return .xrun
        case "plugin_crash":
            if let payload = envelope.pluginCrashPayload {
                return .pluginCrash(pluginID: payload.pluginID, reason: payload.reason)
            }
        case "command_rejected":
            if let payload = envelope.commandRejectedPayload {
                return .commandRejected(reason: payload.reason)
            }
        case "project_updated":
            if let payload = envelope.projectUpdatedPayload {
                return .projectUpdated(projectJSON: payload.projectJSON)
            }
        default:
            break
        }

        return .unknown(rawJSON: json)
    }

    func popEventJSON() -> String? {
        if let api = native {
            var buffer = Array<CChar>(repeating: 0, count: 4096)
            let len = api.popEvent(handle, &buffer, buffer.count)
            guard len > 0 else { return nil }
            return String(cString: buffer)
        }

        return "{\"type\":\"transport_update\",\"payload\":{\"sample_position\":\(fallbackSamplePosition),\"playing\":\(fallbackPlaying)}}"
    }

    @discardableResult
    func importProject(json: String) -> Bool {
        if let api = native {
            return json.withCString { cstr in
                api.importProject(handle, cstr)
            }
        }
        fallbackProjectJSON = json
        return true
    }

    func exportProjectJSON() -> String? {
        if let api = native {
            var buffer = Array<CChar>(repeating: 0, count: 16 * 1024)
            let len = api.exportProject(handle, &buffer, buffer.count)
            guard len > 0 else { return nil }
            return String(cString: buffer)
        }
        return fallbackProjectJSON
    }

    /// Dev reload flow: unload current dylib + engine handle and try loading latest artifact.
    @discardableResult
    func reload(sampleRate: UInt32 = 48_000, bufferSize: UInt32 = 128) -> Bool {
        let shouldResumePlayback = commandedPlaying
        teardownNative()
        _ = initialize(sampleRate: sampleRate, bufferSize: bufferSize)
        if shouldResumePlayback {
            _ = send(.play)
        }
        return true
    }

    @discardableResult
    private func initialize(sampleRate: UInt32, bufferSize: UInt32) -> Bool {
        native = Self.loadNativeAPI()
        if let api = native {
            handle = api.create(sampleRate, bufferSize, 2, 2)
            if handle == nil {
                native = nil
            }
        }
        return isUsingNativeFFI
    }

    private func teardownNative() {
        if let api = native {
            api.destroy(handle)
            dlclose(api.image)
        }
        handle = nil
        native = nil
    }

    private static func loadNativeAPI() -> NativeAPI? {
        let env = ProcessInfo.processInfo.environment
        let candidates = [
            env["DAW_ENGINE_FFI_DYLIB"],
            "libengine_ffi.dylib",
            "./target/debug/libengine_ffi.dylib",
            "./target/release/libengine_ffi.dylib"
        ].compactMap { $0 }

        for path in candidates {
            guard let image = dlopen(path, RTLD_NOW | RTLD_LOCAL) else { continue }
            guard
                let createSym = dlsym(image, "daw_engine_create_ptr"),
                let destroySym = dlsym(image, "daw_engine_destroy_ptr"),
                let sendSym = dlsym(image, "daw_engine_send_command_json_ptr"),
                let controlSym = dlsym(image, "daw_engine_process_control_ptr"),
                let tickSym = dlsym(image, "daw_engine_tick_ptr"),
                let popSym = dlsym(image, "daw_engine_pop_event_json_ptr"),
                let importSym = dlsym(image, "daw_engine_import_project_json_ptr"),
                let exportSym = dlsym(image, "daw_engine_export_project_json_ptr")
            else {
                dlclose(image)
                continue
            }

            let create = unsafeBitCast(createSym, to: CreateFn.self)
            let destroy = unsafeBitCast(destroySym, to: DestroyFn.self)
            let sendCommand = unsafeBitCast(sendSym, to: SendCommandFn.self)
            let processControl = unsafeBitCast(controlSym, to: ProcessControlFn.self)
            let tick = unsafeBitCast(tickSym, to: TickFn.self)
            let popEvent = unsafeBitCast(popSym, to: PopEventFn.self)
            let importProject = unsafeBitCast(importSym, to: ImportProjectFn.self)
            let exportProject = unsafeBitCast(exportSym, to: ExportProjectFn.self)

            return NativeAPI(
                image: image,
                create: create,
                destroy: destroy,
                sendCommand: sendCommand,
                processControl: processControl,
                tick: tick,
                popEvent: popEvent,
                importProject: importProject,
                exportProject: exportProject
            )
        }

        return nil
    }
}
