/* Minimal Linux microphone capture over miniaudio (16 kHz mono f32).
 * Runtime-dlopens PulseAudio (covers PipeWire via pipewire-pulse) and ALSA. */
#define MA_NO_DECODING
#define MA_NO_ENCODING
#define MA_NO_GENERATION
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_NODE_GRAPH
#define MA_NO_ENGINE
#define MA_ENABLE_ONLY_SPECIFIC_BACKENDS
#define MA_ENABLE_PULSEAUDIO
#define MA_ENABLE_ALSA
#define MA_API static
#define MINIAUDIO_IMPLEMENTATION
#include "miniaudio.h"

#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

typedef void (*asr_capture_cb)(const float *samples, size_t count, void *user);

typedef struct {
    ma_device device;
    asr_capture_cb cb;
    void *user;
} asr_capture_handle;

static void write_err(char *err, size_t err_len, const char *msg, ma_result res) {
    if (err == NULL || err_len == 0) return;
    snprintf(err, err_len, "%s (ma_result=%d: %s)", msg, (int)res, ma_result_description(res));
}

static void on_audio(ma_device *device, void *output, const void *input, ma_uint32 frame_count) {
    (void)output;
    if (input == NULL || frame_count == 0) return;
    asr_capture_handle *h = (asr_capture_handle *)device->pUserData;
    if (h != NULL && h->cb != NULL) {
        h->cb((const float *)input, (size_t)frame_count, h->user);
    }
}

int asr_capture_start(
    uint32_t sample_rate,
    asr_capture_cb cb,
    void *user,
    void **out_handle,
    char *err,
    size_t err_len
) {
    if (out_handle == NULL || cb == NULL || sample_rate == 0) {
        write_err(err, err_len, "invalid capture arguments", MA_INVALID_ARGS);
        return -1;
    }
    asr_capture_handle *h = (asr_capture_handle *)calloc(1, sizeof(asr_capture_handle));
    if (h == NULL) {
        write_err(err, err_len, "out of memory", MA_OUT_OF_MEMORY);
        return -1;
    }
    h->cb = cb;
    h->user = user;

    ma_device_config cfg = ma_device_config_init(ma_device_type_capture);
    cfg.capture.format = ma_format_f32;
    cfg.capture.channels = 1;
    cfg.sampleRate = sample_rate;
    cfg.periodSizeInMilliseconds = 40;
    cfg.dataCallback = on_audio;
    cfg.pUserData = h;

    ma_result r = ma_device_init(NULL, &cfg, &h->device);
    if (r != MA_SUCCESS) {
        write_err(err, err_len, "failed to open microphone", r);
        free(h);
        return -1;
    }
    r = ma_device_start(&h->device);
    if (r != MA_SUCCESS) {
        write_err(err, err_len, "failed to start microphone", r);
        ma_device_uninit(&h->device);
        free(h);
        return -1;
    }
    *out_handle = h;
    return 0;
}

void asr_capture_stop(void *handle) {
    if (handle == NULL) return;
    asr_capture_handle *h = (asr_capture_handle *)handle;
    /* ma_device_uninit stops the audio thread before returning, so on_audio
     * cannot fire after this point. */
    ma_device_uninit(&h->device);
    free(h);
}
