//
//  VideoDecoder.swift
//  SpriteVideo
//

import CSpriteFFmpeg
import SpriteCore

/// An error opening or decoding a video.
public struct VideoError: Error, CustomStringConvertible {

    public var description: String

    init(_ operation: String, code: Int32) {
        var buffer = [CChar](repeating: 0, count: 256)
        av_strerror(code, &buffer, buffer.count)
        let message = String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
        description = "\(operation): \(message)"
    }

    init(_ description: String) {
        self.description = description
    }
}

/// Decodes the frames of a video file's first video stream with FFmpeg, in RGBA.
public final class VideoDecoder {

    /// The decoded frames' size in pixels.
    public let width: Int
    public let height: Int

    /// The size the video is shown at, after its pixel aspect ratio.
    public let displaySize: Vector2

    /// The video's length in seconds.
    public let duration: Double

    private var format: UnsafeMutablePointer<AVFormatContext>?
    private var codec: UnsafeMutablePointer<AVCodecContext>?
    private let streamIndex: Int32
    private let timeBase: Double
    private let startTime: Int64
    private var packet: UnsafeMutablePointer<AVPacket>?
    // The frame shown, and the next one, decoded but not yet due.
    private var shown: UnsafeMutablePointer<AVFrame>?
    private var next: UnsafeMutablePointer<AVFrame>?
    private var shownTime: Double?
    private var nextTime: Double?
    private var isFlushing = false
    private var isFinished = false
    private var scaler: UnsafeMutableRawPointer?

    public init(path: String) throws {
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
        let index = av_find_best_stream(format, AVMEDIA_TYPE_VIDEO, -1, -1, &decoder, 0)
        guard index >= 0, let decoder, let stream = format.pointee.streams[Int(index)] else {
            avformat_close_input(&self.format)
            throw VideoError("\(path) has no video stream that can be decoded")
        }
        streamIndex = index
        codec = avcodec_alloc_context3(decoder)
        avcodec_parameters_to_context(codec, stream.pointee.codecpar)
        status = avcodec_open2(codec, decoder, nil)
        guard status >= 0 else {
            avcodec_free_context(&codec)
            avformat_close_input(&self.format)
            throw VideoError("Opening the decoder for \(path)", code: status)
        }
        let parameters = stream.pointee.codecpar.pointee
        width = Int(parameters.width)
        height = Int(parameters.height)
        let aspect = av_guess_sample_aspect_ratio(format, stream, nil)
        let pixelAspect = aspect.num > 0 && aspect.den > 0 ? Double(aspect.num) / Double(aspect.den) : 1
        displaySize = Vector2(Float((Double(width) * pixelAspect).rounded()), Float(height))
        timeBase = av_q2d(stream.pointee.time_base)
        startTime = stream.pointee.start_time == cffmpeg_no_timestamp() ? 0 : stream.pointee.start_time
        if stream.pointee.duration > 0 {
            duration = Double(stream.pointee.duration) * timeBase
        } else if format.pointee.duration > 0 {
            duration = Double(format.pointee.duration) / Double(AV_TIME_BASE)
        } else {
            duration = 0
        }
        packet = av_packet_alloc()
        shown = av_frame_alloc()
        next = av_frame_alloc()
    }

    deinit {
        cffmpeg_scaler_free(scaler)
        av_frame_free(&shown)
        av_frame_free(&next)
        av_packet_free(&packet)
        avcodec_free_context(&codec)
        avformat_close_input(&format)
    }

    /// The frame to show at a time in seconds, or `nil` if it is the frame last returned.
    /// Before the first frame's time this is the first frame; after the last, the last.
    public func frame(at time: Double) throws -> PixelBuffer? {
        if let shownTime, time < shownTime {
            try seek(to: time)
        }
        var changed = false
        if shownTime == nil {
            guard try decode(into: shown) else { return nil }
            shownTime = presentationTime(of: shown)
            changed = true
        }
        while true {
            if nextTime == nil {
                guard try decode(into: next) else { break }
                nextTime = presentationTime(of: next)
            }
            guard let nextTime, nextTime <= time + 1e-6 else { break }
            swap(&shown, &next)
            shownTime = nextTime
            self.nextTime = nil
            changed = true
        }
        return changed ? try convert(shown) : nil
    }

    private func presentationTime(of frame: UnsafeMutablePointer<AVFrame>?) -> Double {
        guard let frame else { return 0 }
        var timestamp = frame.pointee.best_effort_timestamp
        if timestamp == cffmpeg_no_timestamp() { timestamp = frame.pointee.pts }
        if timestamp == cffmpeg_no_timestamp() { return shownTime ?? 0 }
        return Double(timestamp - startTime) * timeBase
    }

    /// Decodes the next frame; `false` at the end of the video.
    private func decode(into frame: UnsafeMutablePointer<AVFrame>?) throws -> Bool {
        guard !isFinished else { return false }
        av_frame_unref(frame)
        while true {
            let received = avcodec_receive_frame(codec, frame)
            if received >= 0 { return true }
            if received == cffmpeg_error_eof() {
                isFinished = true
                return false
            }
            guard received == cffmpeg_error_again() else { throw VideoError("Decoding", code: received) }
            if isFlushing {
                isFinished = true
                return false
            }
            let read = av_read_frame(format, packet)
            if read < 0 {
                // The end of the file: let the decoder give up the frames it holds.
                isFlushing = true
                avcodec_send_packet(codec, nil)
                continue
            }
            defer { av_packet_unref(packet) }
            guard packet?.pointee.stream_index == streamIndex else { continue }
            let sent = avcodec_send_packet(codec, packet)
            if sent < 0, sent != cffmpeg_error_again() { throw VideoError("Decoding", code: sent) }
        }
    }

    /// Goes back to the last keyframe at or before a time.
    private func seek(to time: Double) throws {
        let target = startTime + Int64((max(0, time) / timeBase).rounded(.down))
        let status = av_seek_frame(format, streamIndex, target, AVSEEK_FLAG_BACKWARD)
        guard status >= 0 else { throw VideoError("Seeking", code: status) }
        avcodec_flush_buffers(codec)
        av_frame_unref(shown)
        av_frame_unref(next)
        shownTime = nil
        nextTime = nil
        isFlushing = false
        isFinished = false
    }

    private func convert(_ frame: UnsafeMutablePointer<AVFrame>?) throws -> PixelBuffer {
        guard let frame else { throw VideoError("No frame to convert") }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        scaler = pixels.withUnsafeMutableBufferPointer { buffer in
            cffmpeg_convert_rgba(scaler, frame, buffer.baseAddress, Int32(width), Int32(height))
        }
        guard scaler != nil else { throw VideoError("Converting frames of this pixel format is not supported") }
        return PixelBuffer(width: width, height: height, pixels: pixels)
    }
}
