#pragma once
#import <QuartzCore/QuartzCore.h>
#import "TiDraggableScrollGeometry.h"

// Optional native participants. No module dependency or JavaScript callback per frame.
@protocol TiDraggableMotionParticipant <NSObject>
- (void)tiDraggableMotion:(NSDictionary *)motion;
@end

// Map the actual UIKit position animation once, then let Core Animation render
// every participant on the same timeline. Preserve the spring's timing curve,
// additive coordinates, velocity and overshoot; never guess a matching duration.
static inline NSDictionary *TiDraggableMotionTrajectory(CALayer *layer)
{
    CAAnimation *candidate = [layer animationForKey:@"position"];
    if (![candidate isKindOfClass:[CABasicAnimation class]]) return nil;
    CABasicAnimation *animation = (CABasicAnimation *)candidate;
    if (animation.duration <= 0.0 || ![animation.fromValue isKindOfClass:[NSValue class]] ||
        ![animation.toValue isKindOfClass:[NSValue class]]) return nil;
    CASpringAnimation *spring = [animation isKindOfClass:[CASpringAnimation class]] ? (CASpringAnimation *)animation : nil;
    if (spring && (spring.mass <= 0.0 || spring.stiffness <= 0.0)) return nil;
    double from = [animation.fromValue CGPointValue].y, to = [animation.toValue CGPointValue].y;
    double targetTop = layer.frame.origin.y;
    double modelPosition = animation.additive ? 0.0 : layer.position.y;
    NSUInteger samples = MIN(2400, MAX(2, (NSUInteger)ceil(animation.duration * 240.0)));
    NSMutableArray *tops = [NSMutableArray arrayWithCapacity:samples + 1];
    NSMutableArray *times = [NSMutableArray arrayWithCapacity:samples + 1];
    for (NSUInteger index = 0; index <= samples; index++)
    {
        double fraction = (double)index / samples;
        double position = spring ? TiDraggableSpringPosition(from, to, spring.mass, spring.stiffness,
            spring.damping, spring.initialVelocity, fraction * animation.duration) : from + (to - from) * fraction;
        [tops addObject:@(index == samples ? targetTop : targetTop + position - modelPosition)];
        [times addObject:@(fraction)];
    }
    return @{ @"animation": animation, @"tops": tops, @"keyTimes": times, @"top": @(targetTop) };
}
