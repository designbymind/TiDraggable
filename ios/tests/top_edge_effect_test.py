#!/usr/bin/env python3
"""Run production hide/restore methods with Foundation state doubles, not UIKit rendering."""
from pathlib import Path
import subprocess
import tempfile

source = (Path(__file__).resolve().parents[1] / 'Classes/TiDraggableGesture.m').read_text()
start = source.index('- (void)hideTopEdgeEffect\n{')
end = source.index('\n- (void)updateScrollTopFromDisplayLink:', start)
methods = source[start:end]
harness = r'''
#import <Foundation/Foundation.h>
#include <assert.h>
@interface Edge : NSObject
@property(nonatomic) BOOL hidden;
@end
@implementation Edge
@end
@interface UIScrollView : NSObject
@property(nonatomic, retain) Edge *topEdgeEffect;
@end
@implementation UIScrollView
- (instancetype)init { if ((self = [super init])) self.topEdgeEffect = [[[Edge alloc] init] autorelease]; return self; }
- (void)dealloc { [_topEdgeEffect release]; [super dealloc]; }
@end
// Configuration conversion is the established Titanium helper; the test supplies booleans only.
@interface TiUtils : NSObject
+ (BOOL)boolValue:(id)value def:(BOOL)fallback;
@end
@implementation TiUtils
+ (BOOL)boolValue:(id)value def:(BOOL)fallback { return value ? [value boolValue] : fallback; }
@end
@interface EffectOwner : NSObject {
@public
    UIScrollView *_observedScrollView;
    UIScrollView *_edgeEffectScrollView;
    BOOL _edgeEffectWasHidden;
}
@property(nonatomic, retain) id scrollHandoff;
- (void)hideTopEdgeEffect;
- (void)restoreTopEdgeEffect;
@end
@implementation EffectOwner
PRODUCTION_METHODS
- (void)dealloc { [self restoreTopEdgeEffect]; [_scrollHandoff release]; [_observedScrollView release]; [super dealloc]; }
@end
int main(void) {
    @autoreleasepool {
        EffectOwner *owner = [[EffectOwner alloc] init];
        owner->_observedScrollView = [[UIScrollView alloc] init];
        Edge *edge = owner->_observedScrollView.topEdgeEffect;
        for (id handoff in @[@{}, @{ @"preserveTopEdgeEffect": @NO }, @"invalid"]) {
            owner.scrollHandoff = handoff;
            edge.hidden = NO;
            [owner hideTopEdgeEffect]; assert(edge.hidden);
            [owner hideTopEdgeEffect]; // Repeated updates cannot replace the saved visibility.
            [owner restoreTopEdgeEffect]; assert(!edge.hidden);
            [owner restoreTopEdgeEffect]; assert(!edge.hidden);
            edge.hidden = YES;
            [owner hideTopEdgeEffect]; [owner restoreTopEdgeEffect]; assert(edge.hidden);
        }
        owner.scrollHandoff = @{ @"preserveTopEdgeEffect": @YES };
        edge.hidden = NO; [owner hideTopEdgeEffect]; assert(!edge.hidden);
        [owner restoreTopEdgeEffect]; assert(!edge.hidden);
        edge.hidden = YES; [owner hideTopEdgeEffect]; assert(edge.hidden);
        [owner restoreTopEdgeEffect]; assert(edge.hidden);
        owner.scrollHandoff = @{}; edge.hidden = NO; [owner hideTopEdgeEffect]; assert(edge.hidden);
        owner.scrollHandoff = @{ @"preserveTopEdgeEffect": @YES };
        [owner hideTopEdgeEffect]; assert(!edge.hidden); // Restore suppression already owned by this module.
        [owner restoreTopEdgeEffect]; assert(!edge.hidden);
        [owner->_observedScrollView release]; owner->_observedScrollView = nil;
        [owner hideTopEdgeEffect]; [owner restoreTopEdgeEffect];
        [owner release];
        puts("PASS default/false suppression, opt-in preservation, originally hidden effects, repeated calls, option changes, nil views and cleanup (state doubles; no UIKit rendering).");
    }
}
'''.replace('PRODUCTION_METHODS', methods)
with tempfile.TemporaryDirectory(prefix='draggable-edge-effect-') as directory:
    path = Path(directory)
    (path / 'test.m').write_text(harness)
    subprocess.run(['xcrun', '--sdk', 'macosx', 'clang', '-fno-objc-arc', '-framework', 'Foundation', str(path / 'test.m'), '-o', str(path / 'test')], check=True)
    subprocess.run([str(path / 'test')], check=True)
