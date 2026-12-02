//
//  VideoSoundDecoder.swift
//  SpriteVideo
//

import CSpriteFFmpeg

/// Decodes the sound of a video file's first audio stream with FFmpeg, as interleaved 32-bit
/// float samples at a chosen rate and channel count.
public final class VideoSoundDecoder {

    /// Sample frames per second of the decoded samples.
    public let sampleRate: Int

    /// Samples in each sample frame.
    public let channels: Int

    private var format: UnsafeMutablePointer<AVFormatContext>?
    private var codec: UnsafeMutablePointer<AVCodecContext>?
    private var resampler: OpaquePointer?
    private let streamIndex: Int32
    private let timeBase: Double
    private let startTime: Int64
    // The sound's length in seconds, if the file gives it.
    private let duration: Double?
    private var packet: UnsafeMutablePointer<AVPacket>?
    private var frame: UnsafeMutablePointer<AVFrame>?
    // The time of the next sample decoded, once known.
    private var position: Double?
    // Samples before this time, after a seek, are dropped.
    private var start: Double = 0
    private var isFlushing = false
    private var isDrained = false

    /// Opens a video's sound, or returns `nil` if the video has none that can be decoded.
    public init?(path: String, sampleRate: Int, channels: Int) throws {
        self.sampleRate = sampleRate
        self.channels = channels
        var format: UnsafeMutablePointer<AVFormatContext>?
        var status = avformat_open_input(&format, path, nil, nil)
        guard status >= 0, let format else { throw VideoError("Opening \(path)", code: status) }
        self.format = format
        status = avformat_find_stream_info(format, nil)
        guard status >= 0 else {
            avformat_close_input(&self.format)
            throw VideoError("Reading \(path)", code: status)
        }
        var decoder: UnsafePointer<AVCodec>?
        let index = av_find_best_stream(format, AVMEDIA_TYPE_AUDIO, -1, -1, &decoder, 0)
        guard index >= 0, let decoder, let stream = format.pointee.streams[Int(index)] else {
            avformat_close_input(&self.format)
            return nil
        }
        streamIndex = index
        codec = avcodec_alloc_context3(decoder)
        avcodec_parameters_to_context(codec, stream.pointee.codecpar)
        guard avcodec_open2(codec, decoder, nil) >= 0,
              let resampler = cffmpeg_make_resampler(codec, Int32(sampleRate), Int32(channels)) else {
            avcodec_free_context(&codec)
            avformat_close_input(&self.format)
            return nil
        }
        self.resampler = resampler
        timeBase = av_q2d(stream.pointee.time_base)
        startTime = stream.pointee.start_time == cffmpeg_no_timestamp() ? 0 : stream.pointee.start_time
        duration = stream.pointee.duration > 0 ? Double(stream.pointee.duration) * timeBase : nil
        packet = av_packet_alloc()
        frame = av_frame_alloc()
    }

    deinit {
        av_frame_free(&frame)
        av_packet_free(&packet)
        swr_free(&resampler)
        avcodec_free_context(&codec)
        avformat_close_input(&format)
    }

    /// The next decoded samples and the time of the first in seconds, or `nil` at the end.
    public func next() throws -> (time: Double, samples: [Float])? {
        while true {
            guard var (time, samples) = try decodeNext() else { return nil }
            // Drop what comes before a seek's target.
            if time < start {
                let skipped = min(samples.count / channels, Int(((start - time) * Double(sampleRate)).rounded()))
                samples.removeFirst(skipped * channels)
                time += Double(skipped) / Double(sampleRate)
            }
            // Some FFmpeg versions keep the encoder's padding after the end.
            if let duration {
                let kept = max(0, Int(((duration - time) * Double(sampleRate)).rounded()))
                if kept == 0 { return nil }
                if kept * channels < samples.count { samples.removeLast(samples.count - kept * channels) }
            }
            if !samples.isEmpty { return (time, samples) }
        }
    }

    /// Goes to a time in seconds; the next samples start there.
    public func seek(to time: Double) throws {
        let target = startTime + Int64((max(0, time) / timeBase).rounded(.down))
        let status = av_seek_frame(format, streamIndex, target, AVSEEK_FLAG_BACKWARD)
        guard status >= 0 else { throw VideoError("Seeking", code: status) }
        avcodec_flush_buffers(codec)
        swr_free(&resampler)
        resampler = cffmpeg_make_resampler(codec, Int32(sampleRate), Int32(channels))
        position = nil
        start = max(0, time)
        isFlushing = false
        isDrained = false
    }

    private func decodeNext() throws -> (time: Double, samples: [Float])? {
        guard resampler != nil else { return nil }
        while true {
            let received = avcodec_receive_frame(codec, frame)
            if received >= 0 {
                defer { av_frame_unref(frame) }
                if position == nil {
                    var timestamp = frame?.pointee.best_effort_timestamp ?? cffmpeg_no_timestamp()
                    if timestamp == cffmpeg_no_timestamp() { timestamp = frame?.pointee.pts ?? cffmpeg_no_timestamp() }
                    position = timestamp == cffmpeg_no_timestamp() ? start : Double(timestamp - startTime) * timeBase
                }
                let count = Int(frame?.pointee.nb_samples ?? 0)
                if let samples = try resample(frame, inputCount: count) { return samples }
                continue
            }
            if received == cffmpeg_error_eof() {
                // The resampler may still hold the last few samples.
                guard !isDrained else { return nil }
                isDrained = true
                return try resample(nil, inputCount: 0)
            }
            guard received == cffmpeg_error_again() else { throw VideoError("Decoding sound", code: received) }
            if isFlushing { return nil }
            if av_read_frame(format, packet) < 0 {
                isFlushing = true
                avcodec_send_packet(codec, nil)
                continue
            }
            defer { av_packet_unref(packet) }
            guard packet?.pointee.stream_index == streamIndex else { continue }
            let sent = avcodec_send_packet(codec, packet)
            if sent < 0, sent != cffmpeg_error_again() { throw VideoError("Decoding sound", code: sent) }
        }
    }

    private func resample(_ frame: UnsafeMutablePointer<AVFrame>?, inputCount: Int) throws -> (time: Double, samples: [Float])? {
        let capacity = Int(cffmpeg_resampled_capacity(resampler, Int32(inputCount)))
        guard capacity > 0 else { return nil }
        var samples = [Float](repeating: 0, count: capacity * channels)
        let written = samples.withUnsafeMutableBufferPointer { buffer in
            cffmpeg_resample(resampler, frame, buffer.baseAddress, Int32(capacity))
        }
        guard written >= 0 else { throw VideoError("Resampling sound", code: written) }
        guard written > 0 else { return nil }
        samples.removeLast((capacity - Int(written)) * channels)
        let time = position ?? start
        position = time + Double(written) / Double(sampleRate)
        return (time, samples)
    }
}
