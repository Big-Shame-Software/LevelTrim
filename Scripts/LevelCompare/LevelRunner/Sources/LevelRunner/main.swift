import Foundation
import LevelTrimCore

// LevelRunner <input> <outputDir>
// Runs AudioProcessor in Just level mode, AIFF output, and prints:
//   output: <path> seconds: <t>

func runMain() throws {
    let args = CommandLine.arguments
    guard args.count == 3 else {
        throw RunnerUsageError()
    }
    var s = ProcessingSettings()
    s.mode = .level
    s.outputFormat = .aiff
    let start = Date()
    let r = try AudioProcessor.process(
        input: URL(filePath: args[1]),
        outputDirectory: URL(filePath: args[2]),
        settings: s)
    print("output:", r.outputURL.path, "seconds:", Date().timeIntervalSince(start))
}

struct RunnerUsageError: Error, CustomStringConvertible {
    var description: String { "usage: LevelRunner <input> <outputDir>" }
}

do {
    try runMain()
} catch {
    FileHandle.standardError.write(Data("error: \(error)\n".utf8))
    exit(1)
}
