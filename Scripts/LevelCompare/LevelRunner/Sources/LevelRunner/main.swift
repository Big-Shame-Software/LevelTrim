import Foundation
import LevelTrimCore

// LevelRunner <input> <outputDir> [trim]
// Runs AudioProcessor in Just level mode (or Level and truncate silence with
// default settings when "trim" is given), AIFF output, and prints:
//   output: <path> seconds: <t> pauses: <n>

func runMain() throws {
    let args = CommandLine.arguments
    guard args.count == 3 || (args.count == 4 && args[3] == "trim") else {
        throw RunnerUsageError()
    }
    var s = ProcessingSettings()
    s.mode = args.count == 4 ? .levelAndTrim : .level
    s.outputFormat = .aiff
    let start = Date()
    let r = try AudioProcessor.process(
        input: URL(filePath: args[1]),
        outputDirectory: URL(filePath: args[2]),
        settings: s)
    print("output:", r.outputURL.path, "seconds:", Date().timeIntervalSince(start), "pauses:", r.shortenedPauses)
}

struct RunnerUsageError: Error, CustomStringConvertible {
    var description: String { "usage: LevelRunner <input> <outputDir> [trim]" }
}

do {
    try runMain()
} catch {
    FileHandle.standardError.write(Data("error: \(error)\n".utf8))
    exit(1)
}
