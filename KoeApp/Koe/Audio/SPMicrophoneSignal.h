#pragma once

#include <CoreAudio/CoreAudio.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>

// A meter only. Never gate, trim or manufacture PCM on the way to ASR.
typedef struct {
    bool hasBuffer;
    bool hasSignal;
    bool previousBufferVaried;
    float level;
} SPMicrophoneSignal;

static inline bool SPInputNeedsSignal(UInt32 transport) {
    return transport == kAudioDeviceTransportTypeBluetooth ||
           transport == kAudioDeviceTransportTypeBluetoothLE ||
           transport == kAudioDeviceTransportTypeUnknown;
}

static inline SPMicrophoneSignal SPMeasureInput(SPMicrophoneSignal meter,
                                               const int16_t *pcm, UInt32 count) {
    if (!count) return meter;

    // During a Bluetooth profile switch Core Audio can return whole buffers
    // of zeros. Ignore DC, isolated clicks and +/-1 LSB conversion noise.
    // Two consecutive varying buffers (~100 ms) need no speech-level cutoff.
    double energy = 0;
    UInt32 active = 0;
    int lo = INT16_MAX, hi = INT16_MIN;
    for (UInt32 i = 0; i < count; ++i) {
        int sample = pcm[i];
        if (sample < lo) lo = sample;
        if (sample > hi) hi = sample;
        if (sample < -1 || sample > 1) ++active;
        energy += (double)sample * sample;
    }
    bool varied = hi - lo >= 4 && active >= 8;
    meter.hasBuffer = true;
    meter.hasSignal |= meter.previousBufferVaried && varied;
    meter.previousBufferVaried = varied;

    // Show -60 to -12 dBFS, with immediate attack and a short decay.
    double rms = sqrt(energy / count) / 32768.0;
    float level = (float)fmin(1.0, (20 * log10(fmax(0.001, rms)) + 60) / 48);
    meter.level = fmaxf(level, meter.level * 0.65f);
    return meter;
}

typedef enum {
    SPMicPreparing,
    SPMicNoSignal,
    SPMicListening
} SPMicStage;

static inline SPMicStage SPMicStageForInput(SPMicrophoneSignal meter,
                                            UInt32 transport, double elapsedMs) {
    if (SPInputNeedsSignal(transport) ? meter.hasSignal : meter.hasBuffer) {
        return SPMicListening;
    }
    // A very quiet room or a muted headset can also produce digital silence.
    // Explain the wait without claiming that a timeout proved readiness.
    return elapsedMs >= 2500 ? SPMicNoSignal : SPMicPreparing;
}
