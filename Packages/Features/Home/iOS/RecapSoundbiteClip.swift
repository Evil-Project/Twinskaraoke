import AVFoundation
import Foundation

/// Turns a soundbite into a clip that starts at once and is about as loud as
/// the others.
nonisolated enum RecapSoundbiteClip {
    struct Cut: Equatable, Sendable {
        /// The first sample that isn't silent.
        let start: Int
        let end: Int
        let gain: Float
    }

    /// The website's measure: skip the silence, then bring the average of what
    /// is heard to the same level without clipping the loudest sample.
    static func cut(_ samples: UnsafeBufferPointer<Float>, sampleRate: Double, seconds: Double) -> Cut {
        let start = samples.firstIndex { abs($0) > 0.02 } ?? 0
        let end = min(samples.count, start + Int((seconds * sampleRate).rounded(.up)))
        var sum = 0.0, count = 0, peak: Float = 0.01
        for index in start ..< max(start, end) {
            let value = abs(samples[index])
            peak = max(peak, value)
            if value > 0.01 {
                sum += Double(value * value)
                count += 1
            }
        }
        let loudness = count > 0 ? (sum / Double(count)).squareRoot() : 0.1
        return Cut(start: start, end: end, gain: min(Float(0.15 / loudness), 0.9 / peak))
    }

    /// Downloads a soundbite and writes its cut next to the others. Nil when
    /// it can't be loaded; its bubble then shows without a voice.
    @concurrent static func prepare(_ url: URL, seconds: Double, in folder: URL) async -> URL? {
        do {
            let (download, response) = try await URLSession.shared.download(from: url)
            defer { try? FileManager.default.removeItem(at: download) }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let name = UUID().uuidString
            let original = folder.appending(path: "\(name).\(url.pathExtension.isEmpty ? "mp3" : url.pathExtension)")
            try FileManager.default.moveItem(at: download, to: original)
            defer { try? FileManager.default.removeItem(at: original) }
            return try write(AVAudioFile(forReading: original), seconds: seconds, to: folder.appending(path: "\(name).caf"))
        } catch {
            return nil
        }
    }

    static func write(_ file: AVAudioFile, seconds: Double, to output: URL) throws -> URL? {
        let format = file.processingFormat
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)) else { return nil }
        try file.read(into: buffer)
        guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return nil }
        let cut = cut(UnsafeBufferPointer(start: channels[0], count: Int(buffer.frameLength)), sampleRate: format.sampleRate, seconds: seconds)
        let length = cut.end - cut.start
        guard length > 0, let result = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(length)),
              let target = result.floatChannelData
        else { return nil }
        result.frameLength = AVAudioFrameCount(length)
        for channel in 0 ..< Int(format.channelCount) {
            for index in 0 ..< length { target[channel][index] = channels[channel][cut.start + index] * cut.gain }
        }
        try AVAudioFile(forWriting: output, settings: format.settings).write(from: result)
        return output
    }
}
