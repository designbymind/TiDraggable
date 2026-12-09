#import "TiDraggableDragSurface.h"
#include <math.h>

static BOOL TiDraggableSurfaceContainsFirstResponder(UIView *view)
{
    if (view.isFirstResponder) return YES;
    for (UIView *child in view.subviews)
        if (TiDraggableSurfaceContainsFirstResponder(child)) return YES;
    return NO;
}

@implementation TiDraggableDragSurface
@synthesize pan = _pan;
@synthesize allowsButtonDrags = _allowsButtonDrags;

- (instancetype)initWithView:(UIView *)view target:(id<TiDraggableDragSurfaceTarget>)target
    allowUnfocusedTextInput:(BOOL)allowUnfocusedTextInput
{
    if ((self = [super init]))
    {
        _target = target; // The owning gesture invalidates surfaces before releasing them.
        _allowsUnfocusedTextInput = allowUnfocusedTextInput;
        _pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panDetected:)];
        _pan.minimumNumberOfTouches = 1;
        _pan.maximumNumberOfTouches = 1;
        _pan.delegate = self;
        // Deliver ordinary button touches normally; only a recognized vertical pan cancels them.
        _pan.delaysTouchesBegan = NO;
        _pan.delaysTouchesEnded = NO;
        _pan.cancelsTouchesInView = YES;
        [view addGestureRecognizer:_pan];
    }
    return self;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)recognizer
    shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other
{
    if (!_allowsButtonDrags || ![other.view isDescendantOfView:_pan.view] || (![other isKindOfClass:[UITapGestureRecognizer class]] &&
        ![other isKindOfClass:[UILongPressGestureRecognizer class]])) return NO;
    // Let vertical intent resolve before a button's own tap/hold menu recognizer wins.
    for (UIView *view = other.view; view; view = view.superview)
    {
        if ([view isKindOfClass:[UIButton class]]) return YES;
        if (view == _pan.view) break;
    }
    return NO;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)recognizer shouldReceiveTouch:(UITouch *)touch
{
    UIView *surface = _pan.view;
    if (!surface || ![_target dragSurfaceShouldBegin:_pan] || TiDraggableSurfaceContainsFirstResponder(surface)) return NO;
    for (UIView *view = touch.view; view; view = view.superview)
    {
        if ([view conformsToProtocol:@protocol(UITextInput)])
        {
            if (!_allowsUnfocusedTextInput || view.isFirstResponder) return NO;
        }
        else if ([view isKindOfClass:[UIControl class]])
        {
            // Opt in only buttons; sliders, switches and segmented controls retain their gestures.
            if (!_allowsButtonDrags || ![view isKindOfClass:[UIButton class]]) return NO;
        }
        if (view == surface) return YES;
    }
    return NO;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)recognizer
{
    UIPanGestureRecognizer *pan = (UIPanGestureRecognizer *)recognizer;
    if (!pan.view || TiDraggableSurfaceContainsFirstResponder(pan.view) || ![_target dragSurfaceShouldBegin:pan]) return NO;
    CGPoint velocity = [pan velocityInView:pan.view.window ?: pan.view];
    return fabs(velocity.y) > fabs(velocity.x);
}

- (void)panDetected:(UIPanGestureRecognizer *)pan
{
    [_target dragSurfaceDidPan:pan];
}

- (void)invalidate
{
    // Suppress cancellation callbacks while the owning controller is tearing down.
    _target = nil;
    _pan.delegate = nil;
    [_pan removeTarget:self action:@selector(panDetected:)];
    [_pan.view removeGestureRecognizer:_pan];
}

- (void)dealloc
{
    [self invalidate];
    [_pan release];
    [super dealloc];
}
@end
