// Run on an iOS simulator with the real UIKit helper, independently of app data.
#import <UIKit/UIKit.h>
#import "TiDraggableDragSurface.h"
#include <assert.h>

@interface TestSurfaceTarget : NSObject <TiDraggableDragSurfaceTarget>
@property(nonatomic) BOOL allowed;
@property(nonatomic) NSUInteger updates;
@end
@implementation TestSurfaceTarget
- (BOOL)dragSurfaceShouldBegin:(UIPanGestureRecognizer *)pan { return self.allowed; }
- (void)dragSurfaceDidPan:(UIPanGestureRecognizer *)pan { self.updates++; }
@end

@interface TestSurfaceTouch : NSObject
@property(nonatomic, assign) UIView *view;
@end
@implementation TestSurfaceTouch
@end

@interface TestSurfaceField : UITextField
@property(nonatomic) BOOL editingForTest;
@end
@implementation TestSurfaceField
- (BOOL)isFirstResponder { return self.editingForTest; }
@end

@interface TestSurfacePan : UIPanGestureRecognizer
@property(nonatomic) CGPoint testVelocity;
@end
@implementation TestSurfacePan
- (CGPoint)velocityInView:(UIView *)view { return self.testVelocity; }
@end

static BOOL Receives(TiDraggableDragSurface *surface, UIView *view)
{
    TestSurfaceTouch *touch = [TestSurfaceTouch new];
    touch.view = view;
    BOOL result = [surface gestureRecognizer:surface.pan shouldReceiveTouch:(UITouch *)touch];
    [touch release];
    return result;
}

int main(void)
{
    @autoreleasepool {
        TestSurfaceTarget *target = [TestSurfaceTarget new]; target.allowed = YES;
        UIView *root = [UIView new];
        TiDraggableDragSurface *surface = [[TiDraggableDragSurface alloc] initWithView:root target:target allowUnfocusedTextInput:NO];
        assert(Receives(surface, root));
        assert(!surface.pan.delaysTouchesBegan && !surface.pan.delaysTouchesEnded);
        assert(surface.pan.cancelsTouchesInView);

        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem]; [root addSubview:button];
        UILabel *buttonLabel = [UILabel new]; [button addSubview:buttonLabel];
        assert(!Receives(surface, buttonLabel)); // Child labels cannot bypass button protection.
        UISegmentedControl *scope = [UISegmentedControl new]; [root addSubview:scope];
        assert(!Receives(surface, scope));
        TestSurfaceField *field = [TestSurfaceField new]; [root addSubview:field];
        assert(!Receives(surface, field)); // Generic drag surfaces protect all text input by default.
        [surface invalidate]; [surface release];
        surface = [[TiDraggableDragSurface alloc] initWithView:root target:target allowUnfocusedTextInput:YES];
        assert(Receives(surface, field));
        field.editingForTest = YES;
        assert(!Receives(surface, field));
        assert(!Receives(surface, root)); // Editing locks the entire header, not only the text field.
        field.editingForTest = NO;
        UIButton *clear = [UIButton buttonWithType:UIButtonTypeSystem]; [field addSubview:clear];
        assert(!Receives(surface, clear));
        surface.allowsButtonDrags = YES;
        assert(!surface.pan.delaysTouchesBegan && surface.pan.cancelsTouchesInView);
        assert(Receives(surface, buttonLabel));
        assert(Receives(surface, clear));
        assert(!Receives(surface, scope));
        UISlider *slider = [UISlider new]; [root addSubview:slider];
        UISwitch *toggle = [UISwitch new]; [root addSubview:toggle];
        assert(!Receives(surface, slider) && !Receives(surface, toggle));
        UILongPressGestureRecognizer *menu = [[UILongPressGestureRecognizer alloc] initWithTarget:nil action:NULL];
        [button addGestureRecognizer:menu];
        assert([surface gestureRecognizer:surface.pan shouldBeRequiredToFailByGestureRecognizer:menu]);
        [button removeGestureRecognizer:menu]; [root addGestureRecognizer:menu];
        assert(![surface gestureRecognizer:surface.pan shouldBeRequiredToFailByGestureRecognizer:menu]);
        [menu release]; [slider release]; [toggle release];
        field.editingForTest = YES; assert(!Receives(surface, buttonLabel));
        field.editingForTest = NO;
        surface.allowsButtonDrags = NO;
        assert(!Receives(surface, buttonLabel) && !surface.pan.delaysTouchesBegan);
        target.allowed = NO; assert(!Receives(surface, root)); // Existing enabled/keyboard lock.
        target.allowed = YES;

        TestSurfacePan *pan = [[TestSurfacePan alloc] initWithTarget:nil action:NULL]; [root addGestureRecognizer:pan];
        pan.testVelocity = CGPointMake(10, 200); assert([surface gestureRecognizerShouldBegin:pan]);
        pan.testVelocity = CGPointMake(-200, 10); assert(![surface gestureRecognizerShouldBegin:pan]);
        pan.testVelocity = CGPointZero; assert(![surface gestureRecognizerShouldBegin:pan]);
        pan.testVelocity = CGPointMake(10, -200); field.editingForTest = YES;
        assert(![surface gestureRecognizerShouldBegin:pan]);
        field.editingForTest = NO; target.allowed = NO;
        assert(![surface gestureRecognizerShouldBegin:pan]);
        target.allowed = YES;
        UIView *outside = [UIView new]; assert(!Receives(surface, outside)); [outside release];
        [surface invalidate]; [surface invalidate];
        assert(surface.pan.view == nil && surface.pan.delegate == nil);
        assert(!Receives(surface, root));
        [surface release]; [pan release]; [field release]; [scope release]; [buttonLabel release]; [root release]; [target release];
        puts("PASS: optional drag surfaces preserve taps, buttons, clear/scope controls, editing, keyboard lock, vertical intent and repeated cleanup.");
    }
    return 0;
}
