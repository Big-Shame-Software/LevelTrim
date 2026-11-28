# Levelator 1.3.0 binary inspection

Inspected 2026-11-27. The findings below originated from static analysis of this Linux build and do not automatically apply to later versions. The exact executable was subsequently run successfully on the owner's recording; see [historical execution and comparison](HistoricalEngineComparison.md) for runtime evidence and version identification. Earlier "not run" notes below describe the state at the time of those individual inspections. No DSP implementation has been copied into this project.

## Current findings at a glance

The successful main path includes high-pass filtering, a time-shaped gate, two loudness-reduction stages, region fitting, local gain generation, bidirectional smoothing, peak-scaled gain application, and a separate iterative final normalizer. This is substantially more specific than the public overview, but is not a sample-exact reimplementation specification.

The local estimator uses a nominal 5 ms trailing-peak gate at linear amplitude 0.006. Gain spacing is nominally 50 ms, with 40-entry smoothing in both directions. The final normalizer separately measures 50 ms RMS bins and initializes a -18 dB target, -44 dB noise floor, -1 dB sample-peak ceiling, and 0.01 dB internal fit tolerance. These are distinct detectors and settings; none substitutes for the user's later Audacity-style pause removal.

Evidence is static disassembly and constants only. No original executable has been run; no reference-output agreement or listening-test result is claimed. The Python fork's Linux engine has the identical SHA-256 to the archived 1.3.0 Linux engine, so it supplies no independent algorithm revision.

## Identity and method

File: `Levelator-1.3.0-Python2.5/level/linux/level`.
SHA-256: `8126653b93f7fa5d5a687bed946e52762b28365f0e1f3e5a67251a35f8eb457c`.
ELF 32-bit x86 executable. Read using `nm --defined-only --demangle`, `objdump --disassemble --demangle`, `strings`, and `dwarfdump --debug-info`.

The binary retains C++ symbols. The DWARF information inspected covers runtime startup files, not application DSP source. Earlier expectations of rich application debug metadata were incorrect.

## Main processing path

The successful forward path through `main` builds argument arrays, calls stages, and checks their results. Numbered error messages and intermediate filenames corroborate the sequence below. This is static control-flow evidence, not a measured audio-output test. A called module may still contain internal bypasses or special cases.

| Order | Stage | Call-site virtual address |
|---|---|---|
| 1 | `highpass::_tmain` | `0x0807f778` |
| 2 | `gate::_tmain` | `0x0807fbd1` |
| 3 | `reduce_loud_peak::_tmain` | `0x08080041` |
| 4 | `reduce_loud::_tmain` | `0x08080495` |
| 5 | `calc_rms::_tmain` | `0x08080803` |
| 6 | `wrap_segment::wrap_segment` | `0x08080b29` |
| 7 | `calculate_gains::_tmain` | `0x080810d0` |
| 8 | `smooth_gains::_tmain` | `0x08081466` |
| — | `apply_gains::ApplyGains` | `0x08081905` |
| 9 | `normalize::_tmain` | `0x08081d37` |

The highpass output pathname feeds the gate; the successive reduction stages use successive intermediate files. Gain application takes the reduced-audio intermediate and smoothed gains before final normalization.

This build therefore has explicit segmentation and gain-smoothing machinery on its main path. Claims that Levelator categorically contains no gate or high-pass processing are inconsistent with this build. Exact filter response and gate behavior require tracing the called routines.

## Initialized option values

These are string values assigned to named option globals in static initialization beginning at `0x08082db4`. They are not a claim that every value reaches a DSP routine unchanged. Main argument parsing includes configuration-file loading; runtime configuration can affect effective settings.

| Symbol | Initialized value | Assignment instruction address |
|---|---|---|
| `options::noise_threshold` | `0.006` | `8082e12` |
| `options::gain_limit` | `24.0` | `8082eaf` |
| `options::bin_size` | `50` | `8082f1d` |
| `options::highpass__low` | `25.0` | `8082f8b` |
| `options::highpass__high` | `100.0` | `8082ff9` |
| `options::highpass__verbosity` | `0` | `8083067` |
| `options::gate__attenuation_max` | `-12.0` | `80830d5` |
| `options::gate__attenuation_min` | `0.0` | `8083143` |
| `options::gate__threshold_attack` | `-44.0` | `80831b1` |
| `options::gate__threshold_release` | `-44.0` | `808321f` |
| `options::gate__attack` | `250` | `808328d` |
| `options::gate__release` | `750` | `80832fb` |
| `options::gate__hold_time` | `250` | `8083369` |
| `options::gate__buffer_size` | `5` | `80833d7` |
| `options::gate__anticipate_attack` | `250` | `8083445` |
| `options::gate__verbosity` | `0` | `80834b3` |
| `options::normalize__target_level` | `-18.0` | `8083521` |
| `options::level_diff` | `3.0` | `808358f` |
| `options::attack` | `0` | `80835fd` |
| `options::release` | `150` | `808366b` |
| `options::noise_floor` | `-44.0` | `80836d9` |
| `options::peak__level_diff` | `15.0` | `8083747` |
| `options::peak__attack` | `0` | `80837b5` |
| `options::peak__release` | `0` | `8083823` |
| `options::peak__noise_floor` | `-44.0` | `8083891` |
| `options::peak__bin_size` | `50` | `80838ff` |
| `options::peak__verbosity` | `0` | `808396d` |
| `options::tolerance` | `3.5` | `80839db` |
| `options::min_segment_length` | `20` | `8083a49` |
| `options::max_breakpoints` | `30` | `8083ab7` |
| `options::chunk_size` | `2400` | `8083b25` |
| `options::cost_function` | `SSD0` | `8083b93` |

`normalize__target_level = -18.0` agrees with the published RMS target. `bin_size = 50`, `gain_limit = 24.0`, and the timing-related values are recovered defaults; conversion units and exact operational meaning still need verification in the receiving parsers. Highpass low/high values 25 and 100 must not be interpreted as a conventional band-pass without inspecting that implementation.

## Main-path adjustments and hard-coded arguments

After highpass returns a floating-point level value, main subtracts 18 and caps the resulting gate threshold at -40 (`0x0807fa2a` through `0x0807fa61`). It formats that result with `%.1lf` and supplies the same generated threshold to gate attack and release, rather than simply using the initialized -44 strings. The precise meaning of the returned level still needs verification inside highpass.

The segmentation wrapper is passed floating-point constants `0.05` and `-12.0` (`0x08080ae4`, `0x08080af8`); their parameter meanings are not yet established.

## Implications for LevelTrim

Use this as research evidence, not as a sample-exact specification. The previous public descriptions omit processing present in this historical engine. A faithful behavioral comparison should include quiet background noise, abrupt speaker-level changes, and gradual drift. Keep the post-leveling Audacity-style time removal separate from Levelator's own gating and loudness measurement.

Remaining work: trace receiving parsers and configuration overrides; decode gain smoothing and segmentation semantics; confirm final peak ceiling and RMS measurement behavior; compare actual audio outputs. No assertion of compatibility is established by this inspection.

## Segmentation and smoothing follow-up

Static tracing on 2026-11-27; still no execution or audio-output comparison.

### Segmentation evidence

The default cost-function string is `SSD0`. The wrapper forwards `tolerance`, `min_segment_length`, `max_breakpoints`, `chunk_size`, and `cost_function` to the segment module (`0x080b1e06` onward). Its initialized options are listed above; the final effective settings can depend on configuration.

`CCostCalculatorSSD0::GetFitValue` (`0x080ab1c4`) returns the arithmetic mean of the input values over an inclusive interval, using cumulative sums. `CostOneSegment` (`0x080ab25e`) calls `CalculatorData0::RangeSSD` (`0x080aaf3a`). That routine computes:

`sum(x²) - sum(x)² / count`

This is the squared-error cost for a constant-level fit. It establishes piecewise-constant fitting in the segmentation input's numerical domain; this pass has not established the full conversion from audio samples into that domain.

The segment module allocates cost and best-index matrices and evaluates candidate ranges through the cost-calculator interface. This supports an optimization over breakpoints rather than speaker recognition. The complete recurrence, tie-breaking, stopping tolerance, chunk boundaries, and quiet-region handling have not yet been fully reconstructed.

The wrapper labels its negative argument `quiet_delta` in an error message (`0x080b181f`); main passes -12.0 for that argument. It also passes 0.05 as its last double argument. These facts do not yet establish exactly how quiet sections are merged or excluded.

### Smoothing behavior

Main explicitly invokes `smooth_gains` with `-a 40 -b 40` (`0x080813fb`–`0x08081423`). The embedded parser descriptions identify these as attacks for increasing and decreasing gain. The integer values are forwarded directly to the smoother; they are counts of gain-array entries, not demonstrated milliseconds.

`SmoothGains1` (`0x080af95e`) copies the first input entry. When an input entry exceeds the previous output, it starts a linear rise toward that value over the supplied number of entries: increment = (target - previous output) / count. While rising it advances by the stored increment, but drops to the current input and resets if the planned rise would exceed it. Outside a rise, equal or lower input values pass through immediately. A count of one bypasses the rise interpolation. Exact floating-point and edge behavior remains untested.

The caller:

1. Smooths the original gain array forward (`0x080b1062`).
2. Reverses the original input array (`0x080b1255`).
3. Smooths that reversed input into a separate output (`0x080b1281`).
4. Combines the forward output and reverse-aligned second output using elementwise minimum (`0x080b12a1`–`0x080b12fc`).

The backward pass uses the original gains, not the already smoothed forward result. This produces anticipatory reduction before a lower-gain region and delayed gain recovery after it, in addition to smoothing upward changes. It is not a conventional exponential attack/release envelope.

At a gain-entry spacing of 50 ms, 40 entries would span 2 seconds. That timing remains conditional until the gain-file cadence and handling of omitted/zero entries are verified. The reader skips zero-valued parsed entries (`0x080b0fce`–`0x080b0ff8`), so the gain-file representation must be understood before asserting a uniform timeline.

### Design consequence and remaining uncertainty

This version has a distinct region-fitting stage and a bidirectional, linear gain smoother. That is meaningful evidence against assuming a short-release compressor plus global normalization is an exact structural substitute. It does not prove which approach sounds better or supply the entire algorithm.

Next research target: `calculate_gains`, its input/output representations, gain limits, noise threshold, and the interpolation performed by `apply_gains`. Those determine how fitted levels become the actual audio gain curve. The segmentation optimizer and final normalization also retain unresolved details.

## Gain generation and sample application follow-up

Static tracing on 2026-11-27. The following fills in the gain-array-to-audio connection, not the entire loudness estimator or final normalization.

### Gain domain and limiting

The receiving parser explicitly describes `bin-size` in milliseconds (`0x0808df43`) and `gain-limit` in dB (`0x0808df65`). Main passes its initialized `bin_size = 50` and `gain_limit = 24.0` options to gain calculation.

For each analyzed region with positive measured level, the first pass converts the estimator output to dB using `20 * log10(level)` (`0x0808cb08`–`0x0808cb30`), accumulates those dB values, and counts positive results. It derives a reference by dividing the accumulated value by the count (`0x0808cc48`–`0x0808cc64`). Nonpositive estimates are represented by -200 in the intermediate text. This is evidence of an arithmetic average in the dB domain across counted regions, not a duration-weighted whole-file RMS target. The exact region estimator remains to be reconstructed.

In its second pass it subtracts the reference from the region level (`0x0808d3fe`). With the optional limit enabled, it maps that difference through `limit * tanh(difference / limit)` (`0x0808d410`–`0x0808d443`). It then converts the negated dB correction to a linear amplitude multiplier through the reciprocal of `10^(difference/20)` (`0x0808d449`–`0x0808d46d`). Thus the limit is a soft saturation of the correction, not a hard clamp. The limit value defaults to 24 dB in main; configuration and parser enable behavior should still be tested.

The code rounds region end positions onto a bin grid and writes repeated copies of each region gain (`0x0808d4fb`–`0x0808d6af`). The gain file contains linear amplitude multipliers, expanded across time bins before smoothing. Exact endpoint rounding, channel/sample indexing in the region file, and malformed-input cases have not been tested.

### Timing and interpolation

Main explicitly sets `apply_gains::bin_length` to 50 (`0x080818b9`). `ApplyGains` derives frames per block by integer division of `sampleRate * bin_length` by 1000 (`0x08083fc1`–`0x08084003`). At 48 kHz this is 2,400 frames; at 44.1 kHz, 2,205 frames. At other rates integer rounding can affect cadence.

Together with the expanded gain array, this establishes nominal 50 ms gain entries on the default path. The smoother's 40-entry setting therefore corresponds to nominal 2-second linear ramps. This is a ramp span, not an exponential time constant or a guarantee that every transition lasts 2 seconds. Input changes can reset a ramp.

`ApplyGains` interpolates adjacent linear gain multipliers at every frame. For a block of N frames, it starts at gain[i] and increments by `(gain[i+1] - gain[i]) / N`. The final frame uses the increment N-1 times; the following block begins at the next stored gain. All channels at a given frame use the same multiplier (`0x08084091`–`0x0808417b`, `0x080842f0`–`0x08084350`). There is no conversion back to dB for this interpolation.

### Two-pass peak protection before final normalization

The routine reads the smoothed linear gains into a vector and appends a zero endpoint (`0x08083ed1`–`0x08083eec`). It then performs a scan over the audio using the proposed interpolated gains, tracking the maximum absolute resulting sample across channels (`0x080840d2`–`0x08084121`).

It seeks the input back to the beginning (`0x080841b8`–`0x080841d9`) and renders a second pass. During rendering, the gain endpoints are divided by the measured maximum (`0x08084263`–`0x080842c6`) before interpolation and sample multiplication. This is sample-peak normalization of the proposed gain-shaped signal toward unity at this intermediate stage. It is not evidence of oversampled true-peak limiting. The later `normalize` module still runs; this stage is not the final -1 dB output ceiling.

The appended zero endpoint implies a final gain ramp toward zero if the last gain interval is reached. Exact behavior on partial final blocks, silent files, a zero peak maximum, and gain/audio length mismatches needs explicit testing before copying this behavior into an independent implementation.

### Updated conclusion

The default gain path is now substantially clearer: region levels in dB → relative corrections with soft saturation → repeated linear gains on nominal 50 ms bins → bidirectional ramp smoothing → per-frame linear interpolation shared across channels → measured sample-peak scaling → final normalization.

Still unresolved: complete `CalcRMS_GW` behavior and noise exclusion, segmentation selection and quiet-region rules, gate/filter transfer functions, final normalization's clipping control and exact ceiling, and audio-based validation. These remain research findings for the 1.3.0 Linux build rather than a verified duplicate specification.

## Local level estimator and noise exclusion follow-up

Static tracing on 2026-11-27. This section concerns `calculate_gains::CalcRMS_GW` (`0x0808b734`), which the local gain calculator calls at `0x0808cab5`. Do not generalize this routine's behavior to the later `normalize` stage or to newer releases.

### What is measured

The routine reads interleaved double samples with `sf_read_double` (`0x0808bac9`). It maintains a zero-initialized circular buffer of absolute sample values and the maximum value in that buffer. When an overwritten value may have been the maximum, it recomputes the maximum across the buffer (`0x0808bda3`–`0x0808be53`). This is peak-history tracking, not a moving RMS calculation.

After inserting each sample, it tests whether that rolling maximum is strictly greater than the supplied linear noise threshold (`0x0808be55`–`0x0808be67`). Only qualifying samples contribute their squared magnitude and increment the included-sample count (`0x0808be69`–`0x0808be7b`). A sample below threshold can still qualify because of a preceding above-threshold peak in the history window. Equality with the threshold does not qualify on the ordinary finite-value path.

At the end it returns `sqrt(sumOfIncludedSquares / includedSampleCount)` (`0x0808bf0e`–`0x0808bf28`). If no samples qualify it returns zero (`0x0808bf32`). No frequency-weighting filter is applied inside this routine. Filtering earlier in the pipeline remains separate.

### Window and threshold defaults

The parser's `buffer-length` option is explicitly described as seconds. Its default is `0.005` (`0x0808de13`–`0x0808de3f`). The caller constructs the circular-buffer length from `(truncate(sampleRate * bufferLength) + 1) * channels` (`0x0808c38f`–`0x0808c3e8`) and passes it as the estimator's unsigned length argument (`0x0808ca9a`).

This is nominally 5 ms of interleaved sample history, plus one frame, rather than a 50 ms RMS window. At 48 kHz the length is 241 frames times the channel count. Because it runs on interleaved sample values, gating state is shared across channels; it is not a separate speech/noise decision per channel. Fine timing within a frame depends on channel order.

The noise-threshold parser describes a linear amplitude and defaults to `0.006` (`0x0808de4a`–`0x0808de76`, `0x0808deff`–`0x0808df19`). Main also initializes and passes `noise_threshold = 0.006`. This corresponds to approximately -44.44 dBFS amplitude, not exactly -44.0 dBFS.

The circular buffer and maximum are initialized anew for each call, so there is no peak-history state carried from one region-estimator call into the next. The 50 ms bin size established earlier is a separate timing parameter used to place and apply gains.

### Interpretation

For this local stage, the measured quantity is unweighted RMS of samples selected by a short trailing-peak gate. It is not a semantic speech detector: a loud transient or noise burst can activate it. It can retain low-amplitude waveform samples shortly after a peak, instead of discarding every individual sample below threshold, which would distort the RMS estimate.

This historical implementation is more specific than the public description of silence exclusion. It does not establish that the published 50 ms/-44 dB description is false: that description may refer to other stages or versions, and explicitly simplifies the full processor.

Still unresolved: estimator behavior for non-finite input, allocation and extreme-length cases, complete segmentation rules, upstream gate/filter behavior, and final normalization's independent loudness/peak criteria. No binary-output comparison has been performed.

## Final normalization follow-up

Static tracing on 2026-11-27.

### Separate measurement and defaults

`NormalizeArgs` initializes target level -18 dB, fit tolerance 0.01 dB, attack and release 2,000 ms each, noise floor -44 dB, peak output -1 dB, and bin size 50 ms (`0x0809b3be`–`0x0809b42e`). Main supplies its target option to this module; the other values are constructor defaults unless runtime configuration overrides them. The internal 0.01 dB tolerance must not be presented as demonstrated delivered accuracy or confused with the public +/-1 dB allowance.

`InitializeBinArray` reads audio in the chosen bin size, accumulates peak magnitude across channels, and computes RMS. For stereo, it computes each channel's RMS separately and chooses the larger RMS (`0x0809c192`–`0x0809c1cc`). The peak and RMS occupy separate fields of each 24-byte bin (`0x0809c1cf`–`0x0809c21c`).

`CBin::IsSilent` compares the bin RMS with a supplied linear noise floor (`0x0809a98c`). On finite values the bin is silent when RMS is less than or equal to the floor. This is different from the short peak-history test used by local gain calculation. The noise floor is converted from dB to amplitude (`0x0809d0ed`–`0x0809d103`). The static path inspected here does not establish the whole published adaptive-silence procedure; do not silently add it to an exact historical description.

### Peak-constrained gain and smooth transitions

`FinalizeBinArray` sets the candidate gain for each non-silent bin to the smaller of the proposed global gain and `peakCeiling / binPeak` (`0x0809a8de`–`0x0809a906`). Silent bins take the proposed global gain directly. The ceiling is derived from the -1 dB parameter through the dB-to-amplitude conversion (`0x0809d0d3`–`0x0809d0ea`).

`AdjustGains` initializes a boundary-gain array to the proposed global gain, then lowers its values around constrained bins using forward and backward linear ramps and minimum selection (`0x08098912` onward). Attack/release times are divided by the bin duration before this operation (`0x0809c901`–`0x0809c92d`). Thus the final normalizer shapes a time-varying gain curve too; it is not merely a global multiplication after local leveling.

The output writer linearly interpolates boundary gains per frame and uses the same gain for all channels (`0x0809baa8`–`0x0809bb22`). No oversampling or intersample-peak measurement has been established in this path. The sample-peak ceiling is an algorithm constraint; actual written-file peak compliance remains untested.

### Iterative fit

`MainIterationLoop::Go` starts with a gain of one and another estimate based on target amplitude divided by measured input RMS, evaluates adjusted gains, then updates the estimate until its predicted output-level error meets the configured tolerance (`0x0809b006`–`0x0809b192`). `UpdateXEstimate` uses two previous gain/level pairs and a linear secant-style estimate toward the target; if the prior levels coincide it returns the previous estimate (`0x0809f0f4`–`0x0809f171`).

`EstimateOutputLevel_db` excludes bins classified as silent, uses the mean of the two adjacent boundary gains as a representative gain for a bin, accumulates squared gain-scaled bin RMS, and returns `10 * log10(mean energy)` (`0x0809acc0`–`0x0809adcc`). Its loop excludes the final bin. This is a predicted bin-level quantity, not a fresh rendered sample-by-sample RMS measurement on every iteration. A target match in this estimator does not itself prove an exact match in the exported audio.

The module rejects more than two channels (`0x0809c443`–`0x0809c49f`) and has an explicit silent-input error path. LevelTrim should define its own helpful behavior for silent input rather than inherit legacy failures accidentally.

## High-pass and gate follow-up

### Filter

`HighpassArgs::ConvertArgs` converts the initialized 25/100 values into arithmetic midpoint 62.5 and octave-width `log2(100/25) = 2` (`0x08096f0a`–`0x08096f57`). Those become the frequency and bandwidth inputs to a biquad constructor, with filter type 1 and gain argument zero (`0x08097492`–`0x080974d0`).

The type dispatch table at `0x0813d058` maps type 1 to `0x08095aeb`. Its numerator coefficients are proportional to `(1 + cos(w))/2`, `-(1 + cos(w))`, `(1 + cos(w))/2`, which establishes a second-order high-pass response, not a 25–100 Hz band-pass. The alpha calculation uses the octave-width form involving `sinh` (`0x08095a20`–`0x08095a3c`). One independent biquad state is created per channel, including the second state for stereo (`0x080974e9`–`0x08097531`).

The filter stage clamps filtered values to [-1, 1] (`0x0809767c`–`0x08097731`) and accumulates squared output samples by channel. It returns a dB RMS based on the larger channel energy (`0x080978f2`–`0x0809796d`). That returned level explains main's subsequent adaptive gate threshold: `min(filteredFileRMS_dB - 18, -40)`, rounded to one decimal place before being passed to both gate thresholds.

### Gate

The initialized settings, with units confirmed by embedded option descriptions, are attenuation -12 to 0 dB, attack 250 ms, release 750 ms, hold 250 ms, level-meter buffer 5 ms, and anticipation 250 ms. Main replaces the two initialized -44 dB threshold strings with its computed threshold described above.

`CLevelMeter::update` maintains a sliding sum of squared samples by subtracting the outgoing square and adding the incoming square (`0x08093c9c`–`0x08093d2a`). The gate contains explicit open/closed/opening/closing/holding behavior and changing multipliers (`0x08094f10` onward for mono). It writes audio samples rather than deleting time. This is signal attenuation, separate from LevelTrim's requested pause truncation.

The complete stereo decision coupling, anticipation alignment, multiplier conversion, and transitions at file edges still require further reconstruction or reference testing. No claim of spectral denoising follows from the existence of this gate.

## Research outcome and implementation boundary

The core architectural uncertainty is resolved: this engine combines separate local region-based gain shaping and iterative peak-constrained normalization, with filtering and gating upstream. Replacing it with one compressor and one global normalization pass would be a design approximation, not a demonstrated duplicate.

A Swift implementation can now be specified around those measured structures, while retaining the requested independent post-leveling silence truncation. Preserve the distinction between recovered 1.3.0 behavior and deliberate product choices such as modern format decoding, lossless output, safe new-file creation, bounded memory, cancellation, and configurable silence defaults.

The next validation corpus should cover alternating speakers, slow level drift, speech near the noise floor with long pauses, isolated peaks, and asymmetric stereo. Compare both measured gain/loudness behavior and listening quality against original Levelator output before claiming compatibility.

Outstanding for exact equivalence: complete chunk/boundary reconciliation, quiet-region timeline remapping, exact reference aggregation in the upstream reduction stages, all parser/configuration overrides, sample rounding and file-edge behavior, and output comparisons. Later sections narrow some of these uncertainties. These are explicit gaps, not reasons to request approval for routine continued research.

## Upstream reduction and segmentation detail

Static tracing on 2026-11-27.

### Two different reduction criteria

`reduce_loud::AdjustGains` compares each bin's RMS field with a threshold and assigns threshold/binRMS when the RMS exceeds it (`0x080a0e66`–`0x080a0eec`). Otherwise the initial unit gain is retained. It also tracks the resulting peak using the bin's separate peak field. Its main-path level-difference parameter is 3 dB, attack 0 ms, release 150 ms, noise floor -44 dB, and bin size 50 ms.

`reduce_loud_peak::AdjustGains` instead compares the bin peak field with its threshold and assigns threshold/binPeak above it (`0x080a5fc2`–`0x080a6048`). Its main-path parameters are level difference 15 dB, attack 0 ms, release 0 ms, noise floor -44 dB, and bin size 50 ms.

Both stages form their threshold as the product of a stored measured reference and the converted level-difference factor (`0x080a26ae`–`0x080a26bf`, `0x080a772e`–`0x080a773f`). The precise reference aggregation should still be tested, rather than treating the level-difference values as absolute dBFS thresholds. Both subsequently smooth their gains, call `PeakNormalize(1.0)`, and apply them (`0x080a26c8`–`0x080a26f7`, `0x080a7748`–`0x080a7777`). The earlier interpretation of these as generic unexplored modules can now be narrowed to distinct peak-based and RMS-based bin attenuation.

### Quiet-bin exclusion before segmentation

The wrapper loads the input dB level sequence, converts each value to linear amplitude, averages those amplitudes, converts the average back to dB, and adds `quiet_delta` (`0x080b1ae3`–`0x080b1b93`). Main supplies quiet_delta -12 dB.

It retains input entries strictly above that derived threshold, storing their original indices alongside their dB values (`0x080b1c5c`–`0x080b1cf8`). Therefore the segment fitter operates on a compacted set of louder bins, not necessarily a continuous wall-clock sequence. This is another silence/noise decision, independent of the local RMS gate, upstream audio gate, final RMS-bin floor, and requested Audacity pause deletion.

The exact mapping of fitted boundaries back into the full timeline, especially around long quiet gaps, remains unverified.

### Breakpoint optimization

For the default SSD0 path, the factory selects the SSD0 cost calculator and its sum-cost combiner (`0x080abd65`–`0x080abda7`, `0x080af358`–`0x080af39a`).

`CCostCalculatorSD::Cost` enumerates eligible preceding split positions, combines the previously stored prefix cost with the cost of the candidate suffix, and stores the lowest cost and selected preceding index (`0x080ab026`–`0x080ab0f2`). On ordinary finite costs it replaces the best result only for a strictly lower cost, so equal-cost candidates keep the first encountered split. This establishes dynamic programming with backtracking indices rather than merely heuristic peak splitting.

For SSD0, each segment cost is `sum(x²) - sum(x)² / count`; the normalized aggregate cost is `sqrt(cost / chunkCount)` (`0x080ab16e`–`0x080ab1be`). Candidate fitting passes continue while normalized error exceeds the tolerance and the configured breakpoint budget has not been exceeded (`0x080acf38`–`0x080acfb7`). The default tolerance string is 3.5, minimum segment length 20 entries, maximum breakpoints 30, chunk size 2,400 entries.

Because the wrapper compacts quiet bins, do not casually describe 20 entries as exactly one second of original recording or 2,400 entries as exactly two minutes of wall-clock audio. At nominal 50 ms source-bin spacing those durations apply only before accounting for removed quiet entries. Full chunk-boundary reconciliation and minimum-segment edge constraints still need tests.

## Final research status

Every major module on the main path now has a documented role and directly inspected call sites or arithmetic. The principal remaining uncertainty is exact behavioral equivalence at boundaries and across versions, rather than whether a distinct leveling mechanism exists.

Confirmed by file hashing: `LevelatorMP4-main/levelator/linux/level` and the archived Linux 1.3.0 engine both have SHA-256 `8126653b93f7fa5d5a687bed946e52762b28365f0e1f3e5a67251a35f8eb457c`.

The static investigation itself did not produce a Swift processor or an audio-output comparison. Subsequent work added an independent native prototype, described in [ProductRequirements.md](ProductRequirements.md). The repository's silence-trimming fixtures remain separate from the Levelator reference-output comparisons needed to establish a trustworthy duplicate.
