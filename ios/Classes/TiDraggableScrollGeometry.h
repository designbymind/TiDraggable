#ifndef TiDraggableScrollGeometry_h
#define TiDraggableScrollGeometry_h
#include <math.h>

// The same damped-spring solution used to sample the sheet's native spring
// into a compositor-side content-offset animation with identical timing.
static inline double TiDraggableSpringPosition(double from, double to, double mass, double stiffness,
    double damping, double initialVelocity, double time)
{
    double displacement = from - to;
    double velocity = -displacement * initialVelocity;
    double decay = damping / (2.0 * mass);
    double discriminant = decay * decay - stiffness / mass;
    if (fabs(discriminant) < 1e-6)
        return to + exp(-decay * time) * (displacement + (velocity + decay * displacement) * time);
    if (discriminant < 0.0)
    {
        double frequency = sqrt(-discriminant);
        return to + exp(-decay * time) * (displacement * cos(frequency * time) +
            (velocity + decay * displacement) / frequency * sin(frequency * time));
    }
    double root = sqrt(discriminant);
    double first = -decay + root, second = -decay - root;
    double coefficient = (velocity - second * displacement) / (first - second);
    return to + coefficient * exp(first * time) + (displacement - coefficient) * exp(second * time);
}

// Only the automatic safe-area portion grows as the viewport crosses the bar.
// The application's explicit content inset remains relative to the content.
static inline double TiDraggableTopOffsetForVisibleViewport(double contentInset, double safeBoundary, double viewportTop)
{
    double overlap = safeBoundary - viewportTop;
    return -contentInset - (overlap > 0.0 ? overlap : 0.0);
}

// Round the safe-area clamp with matching slopes at both ends of the zone.
static inline double TiDraggableEasedTopOffset(double contentInset, double safeBoundary, double viewportTop,
    double easingDistance)
{
    double overlap = safeBoundary - viewportTop;
    if (!(easingDistance > 0.0) || fabs(overlap) >= easingDistance)
        return TiDraggableTopOffsetForVisibleViewport(contentInset, safeBoundary, viewportTop);

    double fraction = (overlap / easingDistance + 1.0) * 0.5;
    return -contentInset - easingDistance * fraction * fraction;
}

// A bounded impulse response: positive offset lifts content above its resting
// boundary. The last part smoothly reaches exact zero, even at low damping.
static inline double TiDraggableTopSpringOffset(double distance, double duration, double damping, double time)
{
    if (distance <= 0.0 || duration <= 0.0 || time <= 0.0 || time >= duration) return 0.0;
    damping = fmin(1.0, fmax(0.01, damping));
    double u = time / duration;
    double response;
    if (damping >= 0.9999)
        response = 6.0 * u * exp(1.0 - 6.0 * u);
    else
    {
        double frequency = 6.0 * sqrt(1.0 - damping * damping);
        double peakTime = acos(damping) / frequency;
        double peak = exp(-6.0 * damping * peakTime) * sin(frequency * peakTime);
        response = exp(-6.0 * damping * u) * sin(frequency * u) / peak;
    }
    if (u > 0.65)
    {
        double tail = (u - 0.65) / 0.35;
        response *= 1.0 - tail * tail * tail * (10.0 + tail * (-15.0 + 6.0 * tail));
    }
    return distance * response;
}

// Invert a monotonic cubic timing curve so a boundary crossing expressed in
// animation progress can schedule the independent spring in elapsed time.
static inline double TiDraggableTimeForProgress(double progress, double x1, double y1, double x2, double y2)
{
    double low = 0.0, high = 1.0;
    for (unsigned iteration = 0; iteration < 32; iteration++)
    {
        double t = (low + high) * 0.5, inverse = 1.0 - t;
        double y = 3.0 * inverse * inverse * t * y1 + 3.0 * inverse * t * t * y2 + t * t * t;
        if (y < progress) low = t;
        else high = t;
    }
    double t = (low + high) * 0.5, inverse = 1.0 - t;
    return 3.0 * inverse * inverse * t * x1 + 3.0 * inverse * t * t * x2 + t * t * t;
}

#endif

// Shared by interactive follower layout and sampled native spring trajectories.
static inline double TiDraggableFollowerAnchor(double sheetTop, int hasAttachDetent, double attachTop)
{
    return hasAttachDetent ? fmax(sheetTop, attachTop) : sheetTop;
}

static inline double TiDraggableFollowerFadeProgress(double sheetTop, double visibleTop, double hiddenTop)
{
    return fmin(1.0, fmax(0.0, (sheetTop - visibleTop) / (hiddenTop - visibleTop)));
}
