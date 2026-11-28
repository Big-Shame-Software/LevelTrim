import Foundation
import AVFoundation
import Accelerate

// compare <SRC> <REF> <CANDIDATE>
// Streams three files in 2400-frame blocks (one block = one 50 ms bin at 48 kHz).

func fail(_ msg: String) -> Never {
    FileHandle.standardError.write(Data((msg + "\n").utf8))
    exit(1)
}

let blockFrames: AVAudioFrameCount = 2400
let labels = ["SRC", "REF", "CAND"]

func openFile(_ path: String) -> AVAudioFile {
    do {
        return try AVAudioFile(forReading: URL(fileURLWithPath: path))
    } catch {
        fail("failed to open \(path): \(error)")
    }
}

func percentile(_ sorted: [Double], _ p: Double) -> Double {
    guard !sorted.isEmpty else { return .nan }
    let h = Double(sorted.count - 1) * p
    let lo = Int(h.rounded(.down))
    let hi = min(lo + 1, sorted.count - 1)
    return sorted[lo] + (h - Double(lo)) * (sorted[hi] - sorted[lo])
}

func median(_ values: [Double]) -> Double {
    percentile(values.sorted(), 0.5)
}

func dB(_ r: Double) -> Double {
    20 * log10(max(r, 1e-10))
}

func popStd(_ xs: [Double]) -> Double {
    guard !xs.isEmpty else { return .nan }
    let m = xs.reduce(0, +) / Double(xs.count)
    let v = xs.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(xs.count)
    return v.squareRoot()
}

// OLS slope of y on x.
func olsSlope(x: [Double], y: [Double]) -> Double {
    guard x.count == y.count, !x.isEmpty else { return .nan }
    let n = Double(x.count)
    let mx = x.reduce(0, +) / n
    let my = y.reduce(0, +) / n
    var sxy = 0.0
    var sxx = 0.0
    for i in 0..<x.count {
        sxy += (x[i] - mx) * (y[i] - my)
        sxx += (x[i] - mx) * (x[i] - mx)
    }
    return sxy / sxx
}

func f3(_ x: Double) -> String {
    String(format: "%.3f", x)
}

func run() throws {
    let argv = CommandLine.arguments
    guard argv.count == 4 else {
        fail("usage: compare <SRC> <REF> <CANDIDATE>")
    }
    let files = argv[1...3].map { openFile($0) }
    let paths = Array(argv[1...3])

    // Format checks.
    let fmt0 = files[0].processingFormat
    let sr = fmt0.sampleRate
    let nch = Int(fmt0.channelCount)
    let len0 = files[0].length
    for i in 0..<3 {
        let f = files[i]
        if f.length != len0 {
            fail("frame count mismatch: \(labels[i]) (\(paths[i])) has \(f.length) frames, SRC has \(len0)")
        }
        if f.processingFormat.sampleRate != sr {
            fail("sample rate mismatch: \(labels[i]) is \(f.processingFormat.sampleRate), SRC is \(sr)")
        }
        if Int(f.processingFormat.channelCount) != nch {
            fail("channel count mismatch: \(labels[i]) is \(f.processingFormat.channelCount), SRC is \(nch)")
        }
    }
    print("SRC  = \(paths[0])")
    print("REF  = \(paths[1])")
    print("CAND = \(paths[2])")
    print("frames=\(len0) sampleRate=\(sr) channels=\(nch) binFrames=\(blockFrames)")

    guard let b0 = AVAudioPCMBuffer(pcmFormat: fmt0, frameCapacity: blockFrames),
          let b1 = AVAudioPCMBuffer(pcmFormat: fmt0, frameCapacity: blockFrames),
          let b2 = AVAudioPCMBuffer(pcmFormat: fmt0, frameCapacity: blockFrames) else {
        fail("failed to allocate buffers")
    }
    let bufs = [b0, b1, b2]

    // Per-bin RMS (max over channels) for SRC, REF, CAND.
    var rs = [[Double]](repeating: [], count: 3)
    var sumAB = 0.0   // REF * CAND
    var sumAA = 0.0   // REF^2
    var sumBB = 0.0   // CAND^2
    var framesSeen: Int64 = 0

    // Read exactly the remaining frames: AVAudioFile.read throws eofErr instead of
    // returning 0 frames at end of file.
    while framesSeen < len0 {
        let remaining = len0 - framesSeen
        let want = AVAudioFrameCount(min(Int64(blockFrames), remaining))
        for i in 0..<3 {
            bufs[i].frameLength = 0
            try files[i].read(into: bufs[i], frameCount: want)
            if bufs[i].frameLength != want {
                fail("short read from \(labels[i]) at frame \(framesSeen): got \(bufs[i].frameLength), wanted \(want)")
            }
        }
        let n = Int(want)
        let vn = vDSP_Length(n)

        for i in 0..<3 {
            guard let chans = bufs[i].floatChannelData else { fail("no float channel data") }
            var rMax = 0.0
            for c in 0..<nch {
                var rms: Float = 0
                vDSP_rmsqv(chans[c], 1, &rms, vn)
                rMax = max(rMax, Double(rms))
            }
            rs[i].append(rMax)
        }

        guard let refCh = bufs[1].floatChannelData, let candCh = bufs[2].floatChannelData else {
            fail("no float channel data")
        }
        for c in 0..<nch {
            var dot: Float = 0
            var aa: Float = 0
            var bb: Float = 0
            vDSP_dotpr(refCh[c], 1, candCh[c], 1, &dot, vn)
            vDSP_dotpr(refCh[c], 1, refCh[c], 1, &aa, vn)
            vDSP_dotpr(candCh[c], 1, candCh[c], 1, &bb, vn)
            sumAB += Double(dot)
            sumAA += Double(aa)
            sumBB += Double(bb)
        }
        framesSeen += Int64(n)
    }

    if framesSeen != len0 {
        fail("read \(framesSeen) frames, expected \(len0)")
    }

    let nBins = rs[0].count
    let dbs = rs.map { $0.map(dB) }
    let rSrc = rs[0], rRef = rs[1], rCand = rs[2]
    let dbSrc = dbs[0], dbRef = dbs[1], dbCand = dbs[2]
    let binSec = Double(blockFrames) / sr

    // 1. Correlation.
    let corr = sumAB / (sumAA * sumBB).squareRoot()
    print("bins=\(nBins) binSeconds=\(binSec)")
    print("corr: \(f3(corr))")

    // 2. Jointly active bins (REF and CAND > -35 dB).
    var dAll: [Double] = []
    for b in 0..<nBins where dbRef[b] > -35 && dbCand[b] > -35 {
        dAll.append(dbCand[b] - dbRef[b])
    }
    let absAll = dAll.map { abs($0) }
    let fracWithin1 = dAll.isEmpty ? Double.nan : Double(absAll.filter { $0 <= 1.0 }.count) / Double(absAll.count)
    print("joint-active bins (REF>-35 & CAND>-35): \(dAll.count)")
    print("median d (CAND-REF dB): \(f3(median(dAll)))")
    print("median |d|: \(f3(median(absAll)))")
    print("p90 |d|: \(f3(percentile(absAll.sorted(), 0.9)))")
    print("fraction |d|<=1.0: \(f3(fracWithin1))")

    // 3. Gated levels.
    func gated(_ rr: [Double], _ dbv: [Double]) -> (Double, Int) {
        var sum = 0.0
        var cnt = 0
        for b in 0..<rr.count where dbv[b] > -44 {
            sum += rr[b] * rr[b]
            cnt += 1
        }
        return (cnt == 0 ? .nan : 10 * log10(sum / Double(cnt)), cnt)
    }
    let (gRef, gRefN) = gated(rRef, dbRef)
    let (gCand, gCandN) = gated(rCand, dbCand)
    print("gated level REF (dB, bins REF>-44: \(gRefN)): \(f3(gRef))")
    print("gated level CAND (dB, bins CAND>-44: \(gCandN)): \(f3(gCand))")

    // 4. Window metrics: 10 s = 200 bins, full windows only.
    let winBins = 200
    let nWin = nBins / winBins
    var srcE: [Double] = []
    var refE: [Double] = []
    var candE: [Double] = []
    for w in 0..<nWin {
        var sS = 0.0, sR = 0.0, sC = 0.0
        var cnt = 0
        for b in (w * winBins)..<((w + 1) * winBins) where dbSrc[b] > -44 {
            sS += rSrc[b] * rSrc[b]
            sR += rRef[b] * rRef[b]
            sC += rCand[b] * rCand[b]
            cnt += 1
        }
        if cnt >= 60 {
            let c = Double(cnt)
            srcE.append(10 * log10(sS / c))
            refE.append(10 * log10(sR / c))
            candE.append(10 * log10(sC / c))
        }
    }
    let resid = zip(candE, refE).map { $0 - $1 }
    print("windows: kept \(srcE.count) of \(nWin) full 10 s windows (>=60 active bins, SRC>-44)")
    print("std src_e: \(f3(popStd(srcE)))")
    print("std ref_e: \(f3(popStd(refE)))")
    print("std cand_e: \(f3(popStd(candE)))")
    print("OLS slope ref_e on src_e: \(f3(olsSlope(x: srcE, y: refE)))")
    print("OLS slope cand_e on src_e: \(f3(olsSlope(x: srcE, y: candE)))")
    print("std residual (cand_e - ref_e): \(f3(popStd(resid)))")

    // 5. Spans.
    func spanMedianD(_ startS: Double, _ endS: Double) -> (Double, Int) {
        var ds: [Double] = []
        for b in 0..<nBins {
            let startFrame = Double(b) * Double(blockFrames)
            guard startFrame >= startS * sr && startFrame < endS * sr else { continue }
            if dbRef[b] > -35 && dbCand[b] > -35 {
                ds.append(dbCand[b] - dbRef[b])
            }
        }
        return (median(ds), ds.count)
    }
    let (m1, n1) = spanMedianD(480, 490)
    print("span 480-490 s: joint-active bins \(n1), median d: \(f3(m1))")
    let (m2, n2) = spanMedianD(1600, 1610)
    print("span 1600-1610 s: joint-active bins \(n2), median d: \(f3(m2))")
}

do {
    try run()
} catch {
    fail("error: \(error)")
}
