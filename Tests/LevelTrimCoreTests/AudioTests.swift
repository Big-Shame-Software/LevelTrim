import Testing
import Foundation
import AVFAudio
import AudioToolbox
@testable import LevelTrimCore

private func temporaryFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("LevelTrimTest-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func makeAudio(_ url: URL, rate: Double = 48000, channels: Int = 1,
                       seconds: Double, sample: (Int, Int) -> Float) throws {
    let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: AVAudioChannelCount(channels))!
    let writer = try AVAudioFile(forWriting: url, settings: [AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: rate, AVNumberOfChannelsKey: channels, AVLinearPCMBitDepthKey: 32,
        AVLinearPCMIsFloatKey: true], commonFormat: .pcmFormatFloat32, interleaved: false)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8192)!
    let total = Int(seconds * rate)
    var cursor = 0
    while cursor < total {
        let count = min(8192, total - cursor)
        buffer.frameLength = AVAudioFrameCount(count)
        for c in 0..<channels { for i in 0..<count { buffer.floatChannelData![c][i] = sample(cursor + i, c) } }
        try writer.write(from: buffer)
        cursor += count
    }
}

private func readAudio(_ url: URL) throws -> (AVAudioFile, [[Float]]) {
    let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
    try file.read(into: buffer)
    return (file, (0..<Int(file.processingFormat.channelCount)).map { Array(UnsafeBufferPointer(start: buffer.floatChannelData![$0], count: Int(buffer.frameLength))) })
}

@Test func silenceDetectionIsIndependentOfBufferSizeAndKeepsStereoLinked() throws {
    var settings = SilenceSettings()
    settings.thresholdDB = -20
    let frames = 240000
    let left = (0..<frames).map { i -> Float in i < 48000 || i >= 192000 ? 0.2 : 0 }
    let right = (0..<frames).map { i -> Float in i < 96000 || i >= 192000 ? 0.2 : 0 }
    func detect(chunk: Int) throws -> [Range<Int64>] {
        var detector = try SilenceDetector(settings: settings, sampleRate: 48000)
        left.withUnsafeBufferPointer { a in right.withUnsafeBufferPointer { b in
            for i in stride(from: 0, to: frames, by: chunk) {
                detector.consume(channels: [a.baseAddress! + i, b.baseAddress! + i], frames: min(chunk, frames - i))
            }
        } }
        return detector.finish()
    }
    let whole = try detect(chunk: frames)
    #expect(whole == [108000..<180000])
    #expect(try detect(chunk: 997) == whole)
}

@Test func thresholdAndDurationBoundaries() throws {
    let rate = 1000.0
    func detect(_ value: Float, frames: Int) throws -> [Range<Int64>] {
        let samples = Array(repeating: value, count: frames)
        var detector = try SilenceDetector(settings: SilenceSettings(), sampleRate: rate)
        samples.withUnsafeBufferPointer { detector.consume(channels: [$0.baseAddress!], frames: frames) }
        return detector.finish()
    }
    #expect(try detect(0.1, frames: 1000).isEmpty)
    #expect(try detect(0, frames: 899).isEmpty)
    #expect(try detect(0, frames: 900) == [250..<650])
    var disabled = SilenceSettings()
    disabled.beginning = false; disabled.end = false
    var detector = try SilenceDetector(settings: disabled, sampleRate: rate)
    let silence = Array(repeating: Float.zero, count: 1000)
    silence.withUnsafeBufferPointer { detector.consume(channels: [$0.baseAddress!], frames: 1000) }
    #expect(detector.finish().isEmpty)
}

@Test func bothModesPreserveOrShortenSilenceWithoutChangingOriginal() throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("silence.wav")
    try makeAudio(input, channels: 2, seconds: 3) { _, _ in 0 }
    let original = try Data(contentsOf: input)
    var settings = ProcessingSettings()
    settings.mode = .level
    let level = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    #expect(level.originalDuration == 3)
    #expect(level.outputDuration == 3)
    #expect(level.shortenedPauses == 0)
    settings.mode = .levelAndTrim
    let trim = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    #expect(trim.outputDuration == 0.5)
    #expect(trim.shortenedPauses == 1)
    let (file, samples) = try readAudio(trim.outputURL)
    #expect(file.processingFormat.channelCount == 2)
    #expect(samples.allSatisfy { $0.allSatisfy { $0 == 0 } })
    #expect(try Data(contentsOf: input) == original)
    let duplicate = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    #expect(duplicate.outputURL != trim.outputURL)
    #expect(FileManager.default.fileExists(atPath: trim.outputURL.path))
}

@Test(arguments: OutputFormat.allCases) func nativeExportRoundTrip(format: OutputFormat) throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("tone.wav")
    try makeAudio(input, rate: 44100, channels: 2, seconds: 1) { frame, channel in
        Float(0.1 * sin(2 * .pi * Double(200 + channel * 100) * Double(frame) / 44100))
    }
    var settings = ProcessingSettings()
    settings.mode = .level
    settings.outputFormat = format
    let result = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    let (file, samples) = try readAudio(result.outputURL)
    #expect(file.length == 44100)
    #expect(file.processingFormat.sampleRate == 44100)
    #expect(file.processingFormat.channelCount == 2)
    #expect(samples.flatMap { $0 }.allSatisfy { $0.isFinite && abs($0) <= Float(Leveling.ceiling) + 0.00001 })
    let id = (file.fileFormat.settings[AVFormatIDKey] as! NSNumber).uint32Value
    #expect(id == (format == .alac ? kAudioFormatAppleLossless : format == .flac ? kAudioFormatFLAC : kAudioFormatLinearPCM))
    let second = try AudioProcessor.process(input: result.outputURL, outputDirectory: folder, settings: settings)
    #expect(second.originalDuration == 1)
}

// Levelator 3.0.5 leaves this steady tone unraised (measured on
// Fixtures/LevelatorProbe P1: gap stays 23.5 dB). It sits below the quiet-bin
// threshold of mean level minus 12 dB, so it is excluded from the region fit.
@Test func steadyToneFarBelowMeanIsNotRaisedLikeLevelator() throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("uneven.wav")
    try makeAudio(input, seconds: 18) { frame, _ in
        let t = Double(frame) / 48000
        let gain = t < 8 ? 0.02 : t < 10 ? 0 : 0.3
        return Float(gain * sin(2 * .pi * 180 * t))
    }
    var settings = ProcessingSettings(); settings.mode = .level
    let result = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    let (_, samples) = try readAudio(result.outputURL)
    func rms(_ range: Range<Int>) -> Double {
        sqrt(samples[0][range].reduce(0) { $0 + Double($1) * Double($1) } / Double(range.count))
    }
    let gapDB = 20 * log10(rms(12 * 48000..<16 * 48000) / rms(2 * 48000..<6 * 48000))
    #expect(abs(gapDB - 23.5) < 1)
    #expect(samples[0].allSatisfy { $0.isFinite && abs($0) <= Float(Leveling.ceiling) + 0.00001 })
    #expect(result.outputDuration == 18)
}

// Speech with pauses: a speaker 20 dB quieter than the other is still leveled
// (Levelator 3.0.5 brings the P2/P3 probes to within 1.3 dB; LevelTrim 2.5 dB).
@Test func quietSpeechLikeSpeakerIsLeveled() throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("speakers.wav")
    // 30 s quiet speaker, 30 s loud speaker. Syllables of 200 ms with 80 ms
    // gaps and a 600 ms pause every 3 s; harmonic tone so it is not a pure sine.
    try makeAudio(input, seconds: 60) { frame, _ in
        let t = Double(frame) / 48000
        let inPhrase = t.truncatingRemainder(dividingBy: 3.6) < 3.0
        let syllable = t.truncatingRemainder(dividingBy: 0.28)
        guard inPhrase, syllable < 0.2 else { return 0 }
        let envelope = sqrt(sin(.pi * syllable / 0.2))
        let quiet = t < 30
        let f0 = quiet ? 110.0 : 180.0
        let tone = (1...6).reduce(0.0) { $0 + sin(Double($1) * 2 * .pi * f0 * t) / Double($1) }
        return Float((quiet ? 0.02 : 0.2) * envelope * tone)
    }
    var settings = ProcessingSettings(); settings.mode = .level
    let result = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    let (_, samples) = try readAudio(result.outputURL)
    func rms(_ range: Range<Int>) -> Double {
        sqrt(samples[0][range].reduce(0) { $0 + Double($1) * Double($1) } / Double(range.count))
    }
    let gapDB = abs(20 * log10(rms(38 * 48000..<56 * 48000) / rms(6 * 48000..<24 * 48000)))
    #expect(gapDB < 4)
    #expect(samples[0].allSatisfy { $0.isFinite && abs($0) <= Float(Leveling.ceiling) + 0.00001 })
}

@Test func cancellationLeavesNoOutput() async throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("input.wav")
    try makeAudio(input, seconds: 1) { _, _ in 0 }
    let task = Task.detached {
        withUnsafeCurrentTask { $0?.cancel() }
        return try AudioProcessor.process(input: input, outputDirectory: folder, settings: ProcessingSettings())
    }
    do { _ = try await task.value; Issue.record("Expected cancellation") }
    catch is CancellationError {} 
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["input.wav"])
}

@Test func silenceTruncationPreservesRetainedAudioAwayFromSplice() throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("pause.wav")
    try makeAudio(input, channels: 2, seconds: 6) { frame, channel in
        let t = Double(frame) / 48000
        return t >= 1.5 && t < 4.5 ? 0 : Float(0.2 * (channel == 0 ? 1 : 0.5) * sin(2 * .pi * 200 * t))
    }
    var settings = ProcessingSettings(); settings.mode = .level
    let leveled = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    let (file, full) = try readAudio(leveled.outputURL)
    var detector = try SilenceDetector(settings: settings.silence, sampleRate: 48000)
    full[0].withUnsafeBufferPointer { a in full[1].withUnsafeBufferPointer { b in
        detector.consume(channels: [a.baseAddress!, b.baseAddress!], frames: full[0].count)
    } }
    let cuts = detector.finish()
    #expect(cuts.count == 1)
    settings.mode = .levelAndTrim
    let trimmed = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    let (output, shortened) = try readAudio(trimmed.outputURL)
    #expect(output.length == file.length - cuts.reduce(0) { $0 + $1.count64 })
    #expect(leveled.outputDuration - trimmed.outputDuration > 2.4)
    #expect(leveled.outputDuration - trimmed.outputDuration < 2.6)
    for c in 0..<2 {
        #expect(Array(shortened[c].prefix(40000)) == Array(full[c].prefix(40000)))
        #expect(Array(shortened[c].suffix(40000)) == Array(full[c].suffix(40000)))
    }
}

@Test func justLevelIgnoresInvalidTruncationSettings() throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("tone.wav")
    try makeAudio(input, seconds: 0.1) { frame, _ in Float(0.1 * sin(Double(frame) * 0.1)) }
    var settings = ProcessingSettings(); settings.mode = .level
    settings.silence.minimumDuration = -1
    let result = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    #expect(result.outputDuration == 0.1)
}

@Test func nativeAACInputDecodesToLosslessOutput() throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("compressed.m4a")
    let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!
    do {
        let file = try AVAudioFile(forWriting: input, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 128000],
            commonFormat: .pcmFormatFloat32, interleaved: false)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 48000)!
        buffer.frameLength = 48000
        for i in 0..<48000 { buffer.floatChannelData![0][i] = Float(0.1 * sin(Double(i) * 0.1)) }
        try file.write(from: buffer)
    }
    var settings = ProcessingSettings(); settings.mode = .level
    let result = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    #expect(result.outputURL.pathExtension == "wav")
    #expect(result.originalDuration > 0.9 && result.originalDuration < 1.1)
    #expect(result.outputDuration == result.originalDuration)
}

@Test func cancellationDuringExportRemovesPartialFile() async throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("input.wav")
    try makeAudio(input, seconds: 2) { frame, _ in Float(0.1 * sin(Double(frame) * 0.1)) }
    let task = Task.detached {
        var settings = ProcessingSettings(); settings.mode = .level
        return try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings) { fraction, _ in
            if fraction > 0.71 { withUnsafeCurrentTask { $0?.cancel() } }
        }
    }
    do { _ = try await task.value; Issue.record("Expected cancellation during export") }
    catch is CancellationError {}
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["input.wav"])
}

@Test func segmentFitIsOptimalAgainstBruteForce() throws {
    func ssd(_ v: ArraySlice<Double>) -> Double {
        let mean = v.reduce(0, +) / Double(v.count)
        return v.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
    }
    // Every partition of 0..<n into exactly `segments` pieces of length >= minLength.
    func best(_ v: [Double], from start: Int, segments: Int, minLength: Int) -> Double {
        if segments == 1 { return v.count - start >= minLength ? ssd(v[start...]) : .infinity }
        var result = Double.infinity
        var end = start + minLength
        while end + minLength * (segments - 1) <= v.count {
            result = min(result, ssd(v[start..<end]) + best(v, from: end, segments: segments - 1, minLength: minLength))
            end += 1
        }
        return result
    }
    var seed: UInt64 = 0x5EED
    func next() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) * 30 - 60 }
    for _ in 0..<25 {
        let values = (0..<14).map { _ in next() }
        let regions = try Leveling.fit(values, minLength: 2, maxSegments: 4, tolerance: 0) {}
        #expect(regions.count == 4)
        #expect(regions.first?.lowerBound == 0 && regions.last?.upperBound == values.count)
        #expect(zip(regions, regions.dropFirst()).allSatisfy { $0.upperBound == $1.lowerBound })
        #expect(regions.allSatisfy { $0.count >= 2 })
        let cost = regions.reduce(0) { $0 + ssd(values[$1]) }
        #expect(abs(cost - best(values, from: 0, segments: 4, minLength: 2)) < 1e-9)
    }
}

@Test func segmentFitStopsAtToleranceAndFindsLevelSteps() throws {
    let values = Array(repeating: -20.0, count: 60) + Array(repeating: -32.0, count: 45) + Array(repeating: -18.0, count: 50)
    #expect(try Leveling.fit(values) {} == [0..<60, 60..<105, 105..<155])
    #expect(try Leveling.fit(Array(repeating: -20.0, count: 39)) {} == [0..<39])
    #expect(try Leveling.fit([]) {} == [])
}

// The normalizer must land on its -18 dB target as measured on the written
// audio (energy over 50 ms bins above -44 dB relative to the output peak), not
// only in its own prediction. Speech-like bursts make the loud-passage and gate
// gains change from bin to bin, which is where prediction and output can drift.
@Test func normalizedSpeechLandsOnTargetLevel() throws {
    let folder = try temporaryFolder()
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("bursts.wav")
    try makeAudio(input, seconds: 40) { frame, _ in
        let t = Double(frame) / 48000
        let syllable = t.truncatingRemainder(dividingBy: 0.23)
        guard t.truncatingRemainder(dividingBy: 2.9) < 2.3, syllable < 0.17 else { return 0 }
        let accent = 0.25 + 0.75 * abs(sin(7.3 * floor(t / 0.23)))
        let tone = (1...5).reduce(0.0) { $0 + sin(Double($1) * 2 * .pi * 150 * t) / Double($1) }
        return Float(0.1 * accent * sqrt(sin(.pi * syllable / 0.17)) * tone)
    }
    var settings = ProcessingSettings(); settings.mode = .level
    let result = try AudioProcessor.process(input: input, outputDirectory: folder, settings: settings)
    let (_, samples) = try readAudio(result.outputURL)
    let peak = samples[0].reduce(Float(0)) { max($0, abs($1)) }
    let bins = stride(from: 0, to: samples[0].count - 2399, by: 2400).map { start in
        sqrt(samples[0][start..<start + 2400].reduce(0) { $0 + Double($1) * Double($1) } / 2400)
    }
    let active = bins.filter { $0 > Double(peak) * pow(10, -44.0 / 20) }
    let levelDB = 10 * log10(active.reduce(0) { $0 + $1 * $1 } / Double(active.count))
    #expect(abs(levelDB + 18) < 0.15)
    #expect(peak <= Float(Leveling.ceiling) + 0.00001)
}
