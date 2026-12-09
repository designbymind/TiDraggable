#import <UIKit/UIKit.h>

@protocol TiDraggableDragSurfaceTarget <NSObject>
- (BOOL)dragSurfaceShouldBegin:(UIPanGestureRecognizer *)pan;
- (void)dragSurfaceDidPan:(UIPanGestureRecognizer *)pan;
@end

// One optional external drag area. The sheet/gesture remains the motion owner.
@interface TiDraggableDragSurface : NSObject <UIGestureRecognizerDelegate> {
    id<TiDraggableDragSurfaceTarget> _target;
    UIPanGestureRecognizer *_pan;
    BOOL _allowsUnfocusedTextInput;
    BOOL _allowsButtonDrags;
}
@property(nonatomic, readonly) UIPanGestureRecognizer *pan;
@property(nonatomic) BOOL allowsButtonDrags;
- (instancetype)initWithView:(UIView *)view target:(id<TiDraggableDragSurfaceTarget>)target
    allowUnfocusedTextInput:(BOOL)allowUnfocusedTextInput;
- (void)invalidate;
@end
