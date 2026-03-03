import Foundation

struct ProjectTemplate {
    let name: String
    let sampleRate: Int
    let tempoBpm: Double

    func makeProjectJSON() -> String {
        let safeName = name.isEmpty ? "Untitled" : name
        let payload: [String: Any] = [
            "format_version": 1,
            "name": safeName,
            "sample_rate": sampleRate,
            "tempo_bpm": tempoBpm,
            "tracks": [],
            "buses": [],
            "routes": []
        ]

        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted]),
              let json = String(data: data, encoding: .utf8)
        else {
            return "{\"format_version\":1,\"name\":\"\(safeName)\",\"sample_rate\":\(sampleRate),\"tempo_bpm\":\(tempoBpm),\"tracks\":[],\"buses\":[],\"routes\":[]}"
        }

        return json
    }
}
