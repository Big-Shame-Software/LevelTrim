import Foundation
import AVFAudio
import AudioToolbox
import Accelerate

public enum AudioProcessor {
    public static func process(
        input: URL, outputDirectory: URL, settings: ProcessingSettings,
        progress: @Sendable (Double, String) -> Void = { _, _ in }
    ) throws -> ProcessingResult {
        if settings.mode == .levelAndTrim { try settings.silence.validate() }
        try Task.checkCancellation()
        let workspace = FileManager.default.temporaryDirectory.appending(path: "LevelTrim-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: workspace) }
        let preparedURL = workspace.appending(path: "prepared.caf")
        let leveledURL = workspace.appending(path: "leveled.caf")
        let source: AVAudioFile
        do { source = try reader(input) }
        catch { throw ProcessingError.unsupported("macOS could not decode \(input.lastPathComponent): \(error.localizedDescription)") }
        let format = source.processingFormat
        let rate = format.sampleRate
        guard rate.isFinite, rate > 0, source.length > 0, format.channelCount > 0 else { throw ProcessingError.invalidAudio }
        let frames = source.length
        let binFrames = max(1, Int(rate * 0.05))
        guard binFrames <= Int(UInt32.max), let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(binFrames)) else {
            throw ProcessingError.invalidAudio
        }
        let channelCount = Int(format.channelCount)
        let filters = try (0..<channelCount).map { _ in try HighPass(rate: rate) }
        var bins: [AudioBin] = []
        progress(0, "Reading and analyzing")
        do {
            let prepared = try floatWriter(preparedURL, format: format)
            while source.framePosition < frames {
                try Task.checkCancellation()
                try source.read(into: buffer, frameCount: AVAudioFrameCount(binFrames))
                let count = Int(buffer.frameLength)
                guard count > 0, let channels = buffer.floatChannelData else { throw ProcessingError.invalidAudio }
                var peak: Float = 0, rms: Float = 0
                for c in 0..<channelCount {
                    for i in 0..<count {
                        guard channels[c][i].isFinite else { throw ProcessingError.invalidAudio }
                    }
                    filters[c].process(channels[c], count: count)
                    for i in 0..<count where !channels[c][i].isFinite { throw ProcessingError.invalidAudio }
                    var channelPeak: Float = 0, channelRMS: Float = 0
                    vDSP_maxmgv(channels[c], 1, &channelPeak, vDSP_Length(count))
                    vDSP_rmsqv(channels[c], 1, &channelRMS, vDSP_Length(count))
                    peak = max(peak, channelPeak); rms = max(rms, channelRMS)
                }
                bins.append(AudioBin(rms: Double(rms), peak: Double(peak)))
                try prepared.write(from: buffer)
                if bins.count % 20 == 0 { progress(0.25 * Double(source.framePosition) / Double(frames), "Analyzing levels") }
            }
            prepared.close()
            source.close()
        }
        progress(0.27, "Calculating level adjustments")
        let curve = try Leveling.curve(for: bins) { try Task.checkCancellation() }
        let prepared = try reader(preparedURL)
        var detector = settings.mode == .levelAndTrim ? try SilenceDetector(settings: settings.silence, sampleRate: rate) : nil
        progress(0.32, "Leveling")
        do {
            let leveled = try floatWriter(leveledURL, format: format)
            var index = 0
            while prepared.framePosition < frames {
                try Task.checkCancellation()
                try prepared.read(into: buffer, frameCount: AVAudioFrameCount(binFrames))
                let count = Int(buffer.frameLength)
                guard count > 0, let channels = buffer.floatChannelData else { throw ProcessingError.invalidAudio }
                var gains = (0..<count).map { i in Float(curve[index] + (curve[index + 1] - curve[index]) * Double(i) / Double(binFrames)) }
                for c in 0..<channelCount {
                    gains.withUnsafeMutableBufferPointer { gain in
                        vDSP_vmul(channels[c], 1, gain.baseAddress!, 1, channels[c], 1, vDSP_Length(count))
                    }
                }
                if detector != nil { detector!.consume(channels: (0..<channelCount).map { UnsafePointer(channels[$0]) }, frames: count) }
                try leveled.write(from: buffer)
                index += 1
                if index % 20 == 0 { progress(0.32 + 0.35 * Double(prepared.framePosition) / Double(frames), "Leveling") }
            }
            prepared.close()
            leveled.close()
        }
        let cuts = detector?.finish() ?? []
        let outputFrames = frames - cuts.reduce(0) { $0 + $1.count64 }
        // Containers/encoders do not universally accept an empty stream. Keep
        // zero-length truncation explicit instead of silently changing duration.
        guard outputFrames > 0 else {
            throw ProcessingError.invalidSettings("These silence settings remove the entire recording. Set ‘Truncate to’ above zero.")
        }
        let temporaryOutput = outputDirectory.appending(path: ".LevelTrim-\(UUID().uuidString).\(settings.outputFormat.fileExtension)")
        defer { try? FileManager.default.removeItem(at: temporaryOutput) }
        progress(0.7, cuts.isEmpty ? "Exporting" : "Truncating silence and exporting")
        do {
            let output = try AVAudioFile(forWriting: temporaryOutput,
                                        settings: outputSettings(settings.outputFormat, format: format),
                                        commonFormat: .pcmFormatFloat32, interleaved: false)
            try export(leveledURL, to: output, cuts: cuts, total: frames, progress: progress)
            output.close()
        }
        let validation = try reader(temporaryOutput)
        guard validation.length == outputFrames, validation.processingFormat.channelCount == format.channelCount,
              validation.processingFormat.sampleRate == rate else { throw ProcessingError.outputValidation }
        validation.close()
        try Task.checkCancellation()
        let suffix = settings.mode == .level ? "_leveled" : "_leveled_trimmed"
        let stem = input.deletingPathExtension().lastPathComponent + suffix
        var number = 1
        var outputURL: URL
        while true {
            outputURL = outputDirectory.appending(path: stem + (number == 1 ? "" : "_\(number)") + "." + settings.outputFormat.fileExtension)
            do { try FileManager.default.moveItem(at: temporaryOutput, to: outputURL); break }
            catch {
                guard FileManager.default.fileExists(atPath: outputURL.path) else { throw error }
                number += 1
            }
        }
        progress(1, "Finished")
        return ProcessingResult(outputURL: outputURL, originalDuration: Double(frames) / rate,
                                outputDuration: Double(outputFrames) / rate, shortenedPauses: cuts.count)
    }

    private static func reader(_ url: URL) throws -> AVAudioFile {
        try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
    }

    private static func floatWriter(_ url: URL, format: AVAudioFormat) throws -> AVAudioFile {
        try AVAudioFile(forWriting: url, settings: [AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: format.sampleRate, AVNumberOfChannelsKey: format.channelCount,
            AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true, AVLinearPCMIsNonInterleaved: false],
            commonFormat: .pcmFormatFloat32, interleaved: false)
    }

    private static func outputSettings(_ output: OutputFormat, format: AVAudioFormat) -> [String: Any] {
        var result: [String: Any] = [AVSampleRateKey: format.sampleRate, AVNumberOfChannelsKey: format.channelCount]
        switch output {
        case .wav, .aiff:
            result[AVFormatIDKey] = kAudioFormatLinearPCM
            result[AVLinearPCMBitDepthKey] = 24
            result[AVLinearPCMIsFloatKey] = false
            result[AVLinearPCMIsBigEndianKey] = output == .aiff
            result[AVLinearPCMIsNonInterleaved] = false
        case .alac:
            result[AVFormatIDKey] = kAudioFormatAppleLossless
            result[AVEncoderBitDepthHintKey] = 24
        case .flac:
            result[AVFormatIDKey] = kAudioFormatFLAC
            result[AVEncoderBitDepthHintKey] = 24
        }
        return result
    }

    private static func export(_ url: URL, to output: AVAudioFile, cuts: [Range<Int64>], total: Int64,
                               progress: @Sendable (Double, String) -> Void) throws {
        let file = try reader(url)
        defer { file.close() }
        let format = file.processingFormat
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16384) else { throw ProcessingError.invalidAudio }
        var written: Int64 = 0
        let expected = total - cuts.reduce(0) { $0 + $1.count64 }
        func copy(_ start: Int64, _ end: Int64) throws {
            file.framePosition = start
            while file.framePosition < end {
                try Task.checkCancellation()
                try file.read(into: buffer, frameCount: AVAudioFrameCount(min(16384, end - file.framePosition)))
                guard buffer.frameLength > 0 else { throw ProcessingError.invalidAudio }
                try output.write(from: buffer)
                written += Int64(buffer.frameLength)
                progress(0.7 + 0.29 * Double(written) / Double(expected), "Exporting")
            }
        }
        var cursor: Int64 = 0
        for (index, cut) in cuts.enumerated() {
            try Task.checkCancellation()
            let nextStart = index + 1 < cuts.count ? cuts[index + 1].lowerBound : total
            let half = min(50, cut.lowerBound - cursor, nextStart - cut.upperBound)
            try copy(cursor, cut.lowerBound - half)
            if half > 0 {
                let length = AVAudioFrameCount(half * 2)
                guard let left = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: length),
                      let right = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: length) else { throw ProcessingError.invalidAudio }
                file.framePosition = cut.lowerBound - half
                try file.read(into: left, frameCount: length)
                file.framePosition = cut.upperBound - half
                try file.read(into: right, frameCount: length)
                guard left.frameLength == length, right.frameLength == length,
                      let a = left.floatChannelData, let b = right.floatChannelData else { throw ProcessingError.invalidAudio }
                for c in 0..<Int(format.channelCount) {
                    for i in 0..<Int(length) {
                        let fraction = Float(i) / Float(length)
                        a[c][i] = a[c][i] * (1 - fraction) + b[c][i] * fraction
                    }
                }
                try output.write(from: left)
                written += Int64(length)
            }
            cursor = cut.upperBound + half
        }
        try copy(cursor, total)
    }
}
