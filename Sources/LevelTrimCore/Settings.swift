import Foundation
import AudioToolbox

public enum ProcessingMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case level = "Just level"
    case levelAndTrim = "Level and truncate silence"
    public var id: String { rawValue }
}

public enum OutputFormat: String, CaseIterable, Codable, Sendable, Identifiable {
    case wav = "WAV", aiff = "AIFF", alac = "Apple Lossless", flac = "FLAC"
    public var id: String { rawValue }
    public var fileExtension: String {
        switch self { case .wav: "wav"; case .aiff: "aiff"; case .alac: "m4a"; case .flac: "flac" }
    }
}

public struct SilenceSettings: Codable, Sendable, Equatable {
    public var thresholdDB: Double = -20
    public var minimumDuration: Double = 0.9
    public var retainedDuration: Double = 0.5
    public var beginning = true
    public var middle = true
    public var end = true
    public init() {}
    public func validate() throws {
        guard thresholdDB.isFinite, (-80 ... -20).contains(thresholdDB),
              minimumDuration.isFinite, minimumDuration > 0,
              retainedDuration.isFinite, retainedDuration >= 0,
              retainedDuration <= minimumDuration else {
            throw ProcessingError.invalidSettings("Use a threshold from −80 to −20 dB, a positive minimum duration, and a retained duration between zero and the minimum.")
        }
        guard beginning || middle || end else {
            throw ProcessingError.invalidSettings("Select at least one silence location.")
        }
    }
}

public struct ProcessingSettings: Codable, Sendable {
    public var mode: ProcessingMode = .levelAndTrim
    public var outputFormat: OutputFormat = .wav
    public var silence = SilenceSettings()
    public init() {}
}

public struct ProcessingResult: Sendable {
    public let outputURL: URL
    public let originalDuration: Double
    public let outputDuration: Double
    public let shortenedPauses: Int
}

public enum ProcessingError: LocalizedError {
    case invalidSettings(String), unsupported(String), invalidAudio, outputValidation
    public var errorDescription: String? {
        switch self {
        case .invalidSettings(let message), .unsupported(let message): message
        case .invalidAudio: "The recording is empty or contains invalid audio samples."
        case .outputValidation: "The exported file could not be validated. The original was preserved."
        }
    }
}
