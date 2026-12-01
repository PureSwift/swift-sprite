#ifndef CFFMPEG_SHIM_H
#define CFFMPEG_SHIM_H

#include <errno.h>
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/avutil.h>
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

#endif /* CFFMPEG_SHIM_H */
