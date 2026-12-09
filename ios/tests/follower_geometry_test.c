#include "../Classes/TiDraggableScrollGeometry.h"
#include <assert.h>
#include <stdio.h>

int main(void)
{
    const double middle = 400, collapsed = 728, gap = 12, height = 28;
    // Every possible position, including overshoot and retargeted spring starts.
    for (int top = -120; top <= 850; top++) {
        double anchor = TiDraggableFollowerAnchor(top, 1, middle);
        double origin = anchor - gap - height;
        assert(origin >= middle - gap - height);
        if (top >= middle) assert(fabs((top - (origin + height)) - gap) < 1e-8);
        else assert(fabs(anchor - middle) < 1e-8);
        double fade = TiDraggableFollowerFadeProgress(top, middle, 0);
        assert(fade >= 0 && fade <= 1);
        if (top >= middle) assert(fade == 0);
        if (top <= 0) assert(fade == 1);
    }
    // Sample a direct expansion, direct collapse, and interrupted release.
    const double starts[] = { 0, collapsed, 170, 490 };
    const double ends[] = { collapsed, 0, collapsed, 0 };
    for (int path = 0; path < 4; path++) {
        for (int sample = 0; sample <= 240; sample++) {
            double top = TiDraggableSpringPosition(starts[path], ends[path], 1, 180, 20, 0, sample / 240.0);
            double anchor = TiDraggableFollowerAnchor(top, 1, middle);
            assert(anchor >= middle);
            assert(fabs(anchor - fmax(top, middle)) < 1e-8);
        }
    }
    assert(TiDraggableFollowerAnchor(50, 0, middle) == 50);
    puts("PASS: middle clamp, edge gap, fade boundaries, skipped detents and interrupted spring geometry.");
    return 0;
}
