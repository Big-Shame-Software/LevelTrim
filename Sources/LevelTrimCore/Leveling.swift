import Foundation
import Accelerate

struct AudioBin {
    var rms: Double
    var peak: Double
}

/// Independent implementation. Quiet-bin exclusion, energy region levels and the
/// optimal segment fit follow the recovered 1.0.336 behavior; gating and floors are
/// still approximations. This is not a verified Levelator-compatible engine.
enum Leveling {
    static let ceiling = pow(10.0, -1.0 / 20)
    static let target = pow(10.0, -18.0 / 20)

    static func curve(for bins: [AudioBin], checkpoint: () throws -> Void) throws -> [Double] {
        guard !bins.isEmpty else { return [] }
        let count = bins.count
        let floor = pow(10.0, -44.0 / 20)
        let speech = bins.filter { $0.rms > floor }
        // Digital silence stays digital silence. Extremely quiet input still gets
        // a reference rather than being mistaken for an empty recording.
        let referenceBins = speech.isEmpty ? bins.filter { $0.rms > 0 } : speech
        guard !referenceBins.isEmpty else { return Array(repeating: 1, count: count + 1) }
        let reference = sqrt(referenceBins.reduce(0) { $0 + $1.rms * $1.rms } / Double(referenceBins.count))
        let gateThreshold = min(reference * pow(10, -18.0 / 20), 0.01)
        var gate = Array(repeating: 1.0, count: count)
        var heldUntil = -1
        var envelope = 1.0
        for i in 0..<count {
            if i % 1024 == 0 { try checkpoint() }
            let lookahead = bins[i..<min(count, i + 6)].contains { $0.rms > gateThreshold }
            if lookahead { heldUntil = i + 5 }
            let desired = i <= heldUntil ? 1.0 : pow(10, -12.0 / 20)
            let step = (1 - pow(10, -12.0 / 20)) / (desired > envelope ? 5 : 15)
            envelope += max(-step, min(step, desired - envelope))
            gate[i] = envelope
        }
        var reduction = Array(repeating: 1.0, count: count)
        let peakThreshold = reference * pow(10, 15.0 / 20)
        let rmsThreshold = reference * pow(10, 3.0 / 20)
        for i in 0..<count {
            let peakGain = min(1, peakThreshold / max(bins[i].peak * gate[i], 1e-20))
            let rmsGain = min(1, rmsThreshold / max(bins[i].rms * gate[i] * peakGain, 1e-20))
            reduction[i] = peakGain * rmsGain
        }
        let reduced = bins.indices.map { bins[$0].rms * gate[$0] * reduction[$0] }
        // Quiet-bin exclusion before segmentation: keep bins strictly above the
        // mean linear bin level minus 12 dB (the historical quiet_delta rule).
        // Pauses and room tone sit 20-30 dB below speech in the dB domain and
        // would otherwise dominate both breakpoint placement and region levels.
        let quietThreshold = reduced.reduce(0, +) / Double(count) * pow(10, -12.0 / 20)
        var active = reduced.indices.filter { reduced[$0] > quietThreshold }
        if active.isEmpty { active = reduced.indices.filter { reduced[$0] > 0 } }
        var regions: [(Range<Int>, Double)] = []
        for chunkStart in stride(from: 0, to: active.count, by: 2400) {
            try checkpoint()
            let indices = Array(active[chunkStart..<min(active.count, chunkStart + 2400)])
            let values = indices.map { 20 * log10(reduced[$0]) }
            for region in try fit(values, checkpoint: checkpoint) {
                // Region level is an energy average over its retained bins, not
                // a mean of dB values (which reads low by a variance-dependent amount).
                let energy = region.reduce(0) { $0 + reduced[indices[$1]] * reduced[indices[$1]] } / Double(region.count)
                regions.append((indices[region.lowerBound]..<(indices[region.upperBound - 1] + 1), 10 * log10(energy)))
            }
        }
        let averageDB = regions.isEmpty ? 20 * log10(reference) : regions.reduce(0) { $0 + $1.1 } / Double(regions.count)
        var local = Array(repeating: 1.0, count: count)
        var previousEnd = 0
        var previousGain = 1.0
        for (range, db) in regions {
            let gain = pow(10, -24 * tanh((db - averageDB) / 24) / 20)
            if range.lowerBound > previousEnd {
                for i in previousEnd..<range.lowerBound { local[i] = previousGain }
            }
            for i in range { local[i] = gain }
            previousEnd = range.upperBound
            previousGain = gain
        }
        if previousEnd < count { for i in previousEnd..<count { local[i] = previousGain } }
        local = smooth(local, steps: 40)
        let base = bins.indices.map { gate[$0] * reduction[$0] * local[$0] }
        let shaped = bins.indices.map { AudioBin(rms: bins[$0].rms * base[$0], peak: bins[$0].peak * base[$0]) }
        // The historical normalizer measures audio already peak-scaled to full
        // scale, so its -44 dB silence floor is relative to the shaped peak.
        let shapedPeak = shaped.reduce(0) { max($0, $1.peak) }
        let selected = shaped.indices.filter { shaped[$0].rms > floor * shapedPeak }
        let selectedBins = selected.isEmpty ? shaped.indices.filter { shaped[$0].rms > 0 } : selected

        // Gains are applied at bin boundaries, using the lower of the two
        // neighboring bin gains so interpolation cannot exceed either bin's
        // peak constraint. Predict loudness and peaks from those same boundary
        // gains; predicting from per-bin gains overestimates the output level.
        let boundaryBase = (0...count).map { j in min(base[max(0, j - 1)], base[min(count - 1, j)]) }

        func candidate(_ gain: Double) -> [Double] {
            var endpoints = Array(repeating: gain, count: count + 1)
            for i in 0..<count where bins[i].peak > 0 {
                for j in i...(i + 1) where boundaryBase[j] > 0 {
                    endpoints[j] = min(endpoints[j], ceiling / (bins[i].peak * boundaryBase[j]))
                }
            }
            return smooth(endpoints, steps: 40)
        }
        func level(_ curve: [Double]) -> Double {
            guard !selectedBins.isEmpty else { return 0 }
            return sqrt(selectedBins.reduce(0) { sum, i in
                let value = bins[i].rms * (boundaryBase[i] * curve[i] + boundaryBase[i + 1] * curve[i + 1]) * 0.5
                return sum + value * value
            } / Double(selectedBins.count))
        }
        var low = 0.0
        var high = max(1, target / max(reference, 1e-20))
        while level(candidate(high)) < target && high < 1e6 { high *= 2; try checkpoint() }
        for _ in 0..<32 {
            try checkpoint()
            let mid = (low + high) / 2
            if level(candidate(mid)) < target { low = mid } else { high = mid }
        }
        let normalization = candidate((low + high) / 2)
        return (0...count).map { boundaryBase[$0] * normalization[$0] }
    }

    static func smooth(_ input: [Double], steps: Int) -> [Double] {
        func forward(_ values: [Double]) -> [Double] {
            guard !values.isEmpty else { return [] }
            var output = values
            var remaining = 0
            var increment = 0.0
            for i in 1..<values.count {
                if remaining == 0 && values[i] > output[i - 1] {
                    increment = (values[i] - output[i - 1]) / Double(steps)
                    remaining = steps
                }
                if remaining > 0 {
                    output[i] = min(values[i], output[i - 1] + increment)
                    remaining -= 1
                    if output[i] == values[i] { remaining = 0 }
                }
            }
            return output
        }
        let a = forward(input)
        let b = Array(forward(Array(input.reversed())).reversed())
        return zip(a, b).map { min($0, $1) }
    }

    /// Optimal piecewise-constant fit (sum of squared deviations from each
    /// segment's mean) by dynamic programming. Adds one segment at a time until
    /// the RMS residual is within `tolerance` dB or `maxSegments` is reached.
    /// Ties keep the earliest split. Segments are at least `minLength` entries.
    static func fit(_ values: [Double], minLength: Int = 20, maxSegments: Int = 31,
                    tolerance: Double = 3.5, checkpoint: () throws -> Void) throws -> [Range<Int>] {
        let n = values.count
        guard n > 0 else { return [] }
        var sum = [0.0], squares = [0.0]
        for value in values { sum.append(sum.last! + value); squares.append(squares.last! + value * value) }
        func cost(_ i: Int, _ j: Int) -> Double {
            let total = sum[j] - sum[i]
            return max(0, squares[j] - squares[i] - total * total / Double(j - i))
        }
        func fits(_ total: Double) -> Bool { sqrt(total / Double(n)) <= tolerance }
        guard n >= 2 * minLength, !fits(cost(0, n)) else { return [0..<n] }
        // previous[j]: best cost of covering values[0..<j] with `segments` segments.
        var previous = [Double](repeating: .infinity, count: n + 1)
        for j in minLength...n { previous[j] = cost(0, j) }
        var parents: [[Int]] = []
        var segments = 1
        while segments < maxSegments, (segments + 1) * minLength <= n {
            try checkpoint()
            let k = segments + 1
            var current = [Double](repeating: .infinity, count: n + 1)
            var parent = [Int](repeating: -1, count: n + 1)
            for j in (k * minLength)...n {
                if j % 256 == 0 { try checkpoint() }
                var best = Double.infinity, bestSplit = -1
                for i in ((k - 1) * minLength)...(j - minLength) {
                    let candidate = previous[i] + cost(i, j)
                    if candidate < best { best = candidate; bestSplit = i }
                }
                current[j] = best
                parent[j] = bestSplit
            }
            parents.append(parent)
            previous = current
            segments = k
            if fits(previous[n]) { break }
        }
        var bounds = [n]
        var j = n
        for k in stride(from: segments, through: 2, by: -1) {
            j = parents[k - 2][j]
            bounds.append(j)
        }
        bounds.append(0)
        bounds.reverse()
        return zip(bounds, bounds.dropFirst()).map { $0..<$1 }
    }
}

final class HighPass {
    private let setup: vDSP_biquad_Setup
    private var delay = [Float](repeating: 0, count: 4)
    private let coefficients: [Double]
    init(rate: Double) throws {
        let w = 2 * Double.pi * min(62.5, rate * 0.2) / rate
        let alpha = sin(w) * sinh(log(2) * w / sin(w))
        let a0 = 1 + alpha
        let b0 = (1 + cos(w)) / (2 * a0)
        coefficients = [b0, -(1 + cos(w)) / a0, b0, -2 * cos(w) / a0, (1 - alpha) / a0]
        guard let setup = vDSP_biquad_CreateSetup(coefficients, 1) else { throw ProcessingError.invalidAudio }
        self.setup = setup
    }
    deinit { vDSP_biquad_DestroySetup(setup) }
    func process(_ samples: UnsafeMutablePointer<Float>, count: Int) {
        if count == 1 {
            let x = samples[0]
            let y = Float(coefficients[0]) * x + Float(coefficients[1]) * delay[1]
                + Float(coefficients[2]) * delay[0] - Float(coefficients[3]) * delay[3]
                - Float(coefficients[4]) * delay[2]
            delay = [delay[1], x, delay[3], y]
            samples[0] = y
        } else {
            vDSP_biquad(setup, &delay, samples, 1, samples, 1, vDSP_Length(count))
        }
    }
}
