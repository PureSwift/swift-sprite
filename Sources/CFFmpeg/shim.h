#ifndef CFFMPEG_SHIM_H
#define CFFMPEG_SHIM_H

#include <errno.h>
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/avutil.h>
#include <libswresample/swresample.h>
#include <libswscale/swscale.h>

// Macros Swift can't import.

static inline int cffmpeg_error_again(void) { return AVERROR(EAGAIN); }

static inline int cffmpeg_error_eof(void) { return AVERROR_EOF; }

static inline int64_t cffmpeg_no_timestamp(void) { return AV_NOPTS_VALUE; }

// The scaler, whose context and flags types differ between FFmpeg versions.

/// Converts a frame to RGBA in `pixels`, `width * 4` bytes per row, reusing `scaler`, which
/// starts out `NULL` and is freed with `cffmpeg_scaler_free`. Untagged video converts as
/// BT.601. Returns the scaler, or `NULL` if the frame's format can't be converted.
static inline void *cffmpeg_convert_rgba(void *scaler, const AVFrame *frame, uint8_t *pixels, int width, int height) {
    struct SwsContext *context = sws_getCachedContext((struct SwsContext *)scaler, frame->width, frame->height,
        (enum AVPixelFormat)frame->format, width, height, AV_PIX_FMT_RGBA,
        SWS_BILINEAR | SWS_ACCURATE_RND | SWS_FULL_CHR_H_INT, NULL, NULL, NULL);
    if (!context) return NULL;
    int space = frame->colorspace == AVCOL_SPC_UNSPECIFIED ? SWS_CS_DEFAULT : (int)frame->colorspace;
    sws_setColorspaceDetails(context, sws_getCoefficients(space), frame->color_range == AVCOL_RANGE_JPEG,
        sws_getCoefficients(SWS_CS_DEFAULT), 1, 0, 1 << 16, 1 << 16);
    uint8_t *planes[4] = { pixels, NULL, NULL, NULL };
    int strides[4] = { width * 4, 0, 0, 0 };
    sws_scale(context, (const uint8_t *const *)frame->data, frame->linesize, 0, frame->height, planes, strides);
    return context;
}

static inline void cffmpeg_scaler_free(void *scaler) { sws_freeContext((struct SwsContext *)scaler); }

// The resampler, whose conversion function's types differ between FFmpeg versions.

/// A resampler from a decoder's sound to interleaved 32-bit float samples at a rate with a
/// number of channels, or `NULL` if it can't be made. Free it with `swr_free`.
static inline SwrContext *cffmpeg_make_resampler(const AVCodecContext *codec, int rate, int channels) {
    AVChannelLayout output;
    av_channel_layout_default(&output, channels);
    AVChannelLayout input;
    if (codec->ch_layout.order == AV_CHANNEL_ORDER_UNSPEC || codec->ch_layout.nb_channels == 0) {
        av_channel_layout_default(&input, codec->ch_layout.nb_channels > 0 ? codec->ch_layout.nb_channels : 2);
    } else if (av_channel_layout_copy(&input, &codec->ch_layout) < 0) {
        return NULL;
    }
    SwrContext *resampler = NULL;
    int status = swr_alloc_set_opts2(&resampler, &output, AV_SAMPLE_FMT_FLT, rate, &input, codec->sample_fmt,
        codec->sample_rate, 0, NULL);
    av_channel_layout_uninit(&input);
    av_channel_layout_uninit(&output);
    if (status < 0 || swr_init(resampler) < 0) {
        swr_free(&resampler);
        return NULL;
    }
    return resampler;
}

/// Converts a decoded frame, or with `NULL` the samples the resampler still holds, into at
/// most `capacity` frames of `samples`. Returns the frames written, or a negative error.
static inline int cffmpeg_resample(SwrContext *resampler, const AVFrame *frame, float *samples, int capacity) {
    uint8_t *output[1] = { (uint8_t *)samples };
    if (!frame) return swr_convert(resampler, output, capacity, NULL, 0);
    return swr_convert(resampler, output, capacity, (const uint8_t **)frame->extended_data, frame->nb_samples);
}

/// How many frames converting `count` more input frames can produce at most.
static inline int cffmpeg_resampled_capacity(SwrContext *resampler, int count) {
    return swr_get_out_samples(resampler, count);
}

#endif /* CFFMPEG_SHIM_H */
