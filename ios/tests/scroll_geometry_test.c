#include "../Classes/TiDraggableScrollGeometry.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>

int main(void)
{
    const double dampings[] = { 10, 20, 35.379526735632176, 50 };
    for (unsigned i = 0; i < sizeof(dampings) / sizeof(dampings[0]); i++)
    {
        assert(fabs(TiDraggableSpringPosition(752, 0, 1, 100, dampings[i], 0, 0) - 752) < 0.0001);
        assert(fabs(TiDraggableSpringPosition(752, 0, 1, 100, dampings[i], 0, 15)) < 0.0001);
        assert(isfinite(TiDraggableSpringPosition(752, 0, 1, 100, dampings[i], 2, 0.1)));
    }
    // Native spring parameters captured from the simulator's default detent spring.
    for (unsigned frame = 0; frame <= 240; frame++)
    {
        double y = TiDraggableSpringPosition(752, 0, 1, 423.1039989169007, 35.379526735632176, 0, frame / 240.0);
        double offset = TiDraggableTopOffsetForVisibleViewport(16, 116, y);
        assert(y - offset >= 132 - 0.00001);
    }
    double previous = 10000;
    for (int y = 752; y >= -8; --y)
    {
        double offset = TiDraggableTopOffsetForVisibleViewport(16, 116, y);
        double rowTop = y - offset;
        assert(rowTop >= 132); // The content never travels above its final inset.
        assert(rowTop <= previous);
        if (y <= 116) assert(fabs(rowTop - 132) < 0.0001);
        else assert(offset == -16); // No extra gap before reaching the bar.
        previous = rowTop;
    }
    assert(TiDraggableTopOffsetForVisibleViewport(16, 116, 0) == -132);
    assert(TiDraggableTopOffsetForVisibleViewport(16, 116, 752) == -16);
    assert(TiDraggableTopOffsetForVisibleViewport(40, 116, 0) == -156);

    const double boundary = 62.0;
    const double easingDistance = 32.0;
    assert(TiDraggableEasedTopOffset(0, boundary, 94, easingDistance) == 0);
    assert(TiDraggableEasedTopOffset(0, boundary, 62, easingDistance) == -8);
    assert(TiDraggableEasedTopOffset(0, boundary, 30, easingDistance) == -32);
    assert(TiDraggableEasedTopOffset(0, boundary, 50, 0) == -12);
    double previousContentTop = 94.0;
    for (double top = 93.5; top >= 0; top -= 0.5)
    {
        double contentTop = top - TiDraggableEasedTopOffset(0, boundary, top, easingDistance);
        assert(contentTop >= boundary);
        assert(contentTop <= previousContentTop);
        assert(previousContentTop - contentTop <= 0.5);
        previousContentTop = contentTop;
    }
    assert(previousContentTop == boundary);
    const double ratios[] = { 0.01, 0.3, 0.8, 0.9999, 1.0 };
    const double durations[] = { 0.05, 0.32, 3.0 };
    for (unsigned ratio = 0; ratio < 5; ratio++)
        for (unsigned duration = 0; duration < 3; duration++)
        {
            double peak = 0.0;
            for (unsigned sample = 0; sample <= 10000; sample++)
            {
                double time = durations[duration] * sample / 10000.0;
                double bounce = TiDraggableTopSpringOffset(6, durations[duration], ratios[ratio], time);
                assert(isfinite(bounce) && fabs(bounce) <= 6.00001);
                peak = fmax(peak, bounce);
            }
            assert(peak > 5.99); // Reach the configured upward travel without exceeding it.
            assert(TiDraggableTopSpringOffset(6, durations[duration], ratios[ratio], 0) == 0);
            assert(TiDraggableTopSpringOffset(6, durations[duration], ratios[ratio], durations[duration]) == 0);
            assert(fabs(TiDraggableTopSpringOffset(6, durations[duration], ratios[ratio], durations[duration] * 0.99999)) < 0.000001);
        }
    assert(TiDraggableTopSpringOffset(0, 0.32, 0.8, 0.1) == 0);
    assert(TiDraggableTopSpringOffset(6, 0.32, 0.8, -0.1) == 0);
    assert(TiDraggableTopSpringOffset(6, 0.32, 0.8, 1) == 0);
    // Duration stretches the same trajectory; damping changes its return shape.
    assert(fabs(TiDraggableTopSpringOffset(6, 0.32, 0.8, 0.08) -
        TiDraggableTopSpringOffset(6, 0.64, 0.8, 0.16)) < 0.000001);
    assert(fabs(TiDraggableTopSpringOffset(6, 0.32, 0.3, 0.16) -
        TiDraggableTopSpringOffset(6, 0.32, 1.0, 0.16)) > 0.1);
    assert(-132 + TiDraggableTopSpringOffset(6, 0.32, 0.8, 0.32) == -132);
    for (unsigned sample = 0; sample <= 100; sample++)
    {
        double progress = sample / 100.0;
        assert(fabs(TiDraggableTimeForProgress(progress, 0, 0, 1, 1) - progress) < 0.000001);
    }
    assert(TiDraggableTimeForProgress(0.25, 0.42, 0, 1, 1) > 0.25); // Ease-in arrives later.
    assert(TiDraggableTimeForProgress(0.75, 0, 0, 0.58, 1) < 0.75); // Ease-out arrives earlier.
    puts("PASS: inset boundary, sheet spring, bounded top spring, independent timing/damping and exact resting offset.");
}
