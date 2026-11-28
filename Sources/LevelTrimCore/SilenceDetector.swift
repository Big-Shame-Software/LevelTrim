import Foundation

/// Frame ranges always refer to the leveled file, with channels kept in sync.
public struct SilenceDetector {
    private let settings: SilenceSettings
    private let rate: Double
    private let threshold: Float
    private let minimumFrames: Int64
    private var frame: Int64 = 0
    private var start: Int64?
    private var runs: [Range<Int64>] = []

    public init(settings: SilenceSettings, sampleRate: Double) throws {
        try settings.validate()
        guard sampleRate.isFinite, sampleRate > 0,
              settings.minimumDuration * sampleRate < Double(Int64.max),
              settings.retainedDuration * sampleRate < Double(Int64.max) else {
            throw ProcessingError.invalidSettings("Silence durations are too large for this recording.")
        }
        self.settings = settings
        rate = sampleRate
        threshold = Float(pow(10, settings.thresholdDB / 20))
        minimumFrames = max(1, Int64(settings.minimumDuration * sampleRate))
    }

    public mutating func consume(channels: [UnsafePointer<Float>], frames: Int) {
        for i in 0..<frames {
            let silent = channels.allSatisfy { abs($0[i]) < threshold }
            if silent {
                if start == nil { start = frame }
            } else if let beginning = start {
                if frame - beginning >= minimumFrames { runs.append(beginning..<frame) }
                start = nil
            }
            frame += 1
        }
    }

    public mutating func finish() -> [Range<Int64>] {
        if let beginning = start, frame - beginning >= minimumFrames { runs.append(beginning..<frame) }
        start = nil
        let tolerance = Int64(rate * 0.001)
        let retained = Int64((settings.retainedDuration * rate).rounded())
        return runs.compactMap { run in
            let beginning = run.lowerBound <= tolerance
            let end = run.upperBound >= frame - tolerance
            let enabled = (beginning && settings.beginning) || (end && settings.end)
                || (!beginning && !end && settings.middle)
            let removed = run.count64 - min(retained, run.count64)
            guard enabled, removed > 0 else { return nil }
            let cutStart = run.lowerBound + (run.count64 - removed) / 2
            return cutStart..<(cutStart + removed)
        }
    }
}

extension Range where Bound == Int64 {
    var count64: Int64 { upperBound - lowerBound }
}
