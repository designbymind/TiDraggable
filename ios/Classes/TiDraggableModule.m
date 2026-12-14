/**
 * An enhanced fork of the original TiDraggable module by Pedro Enrique,
 * allows for simple creation of "draggable" views.
 *
 * Copyright (C) 2013 Seth Benjamin
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 * -- Original License --
 *
 * Copyright 2012 Pedro Enrique
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

#import <objc/runtime.h>
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>
#import "TiDraggableModule.h"
#import "TiDraggableGesture.h"
// #import "TiUIiOSNavWindowProxy.h"

static CGRect TiDraggableVisibleRect(UIView *view, UIView *relativeTo)
{
    CALayer *source = view.layer.presentationLayer;
    CALayer *target = relativeTo.layer.presentationLayer;
    if (source == nil || target == nil)
    {
        source = view.layer;
        target = relativeTo.layer;
    }
    return [source convertRect:source.bounds toLayer:target];
}

static void TiDraggableAlignSharedImage(UIView *mover, UIView *destination, CGFloat travel)
{
    CGRect bounds = mover.bounds;
    if (CGRectIsEmpty(bounds) || CGRectIsEmpty(destination.bounds)) return;

    CGRect end = TiDraggableVisibleRect(destination, mover.superview);
    CGFloat x = CGRectGetMidX(end) - mover.center.x;
    CGFloat y = CGRectGetMidY(end) - mover.center.y;
    CGFloat scaleX = 1.0 + (CGRectGetWidth(end) / CGRectGetWidth(bounds) - 1.0) * travel;
    CGFloat scaleY = 1.0 + (CGRectGetHeight(end) / CGRectGetHeight(bounds) - 1.0) * travel;
    [UIView performWithoutAnimation:^{
        mover.transform = CGAffineTransformMake(scaleX, 0.0, 0.0, scaleY, x * travel, y * travel);
    }];
}

static UIImageView *TiDraggableImageSubview(UIView *view)
{
    if ([view isKindOfClass:[UIImageView class]]) return (UIImageView *)view;
    for (UIView *child in view.subviews)
    {
        UIImageView *imageView = TiDraggableImageSubview(child);
        if (imageView != nil) return imageView;
    }
    return nil;
}

static char TiDraggablePreparedImageKey;

// Core Animation decodes an image lazily, on the main thread, the first time its
// layer is committed visibly. For a large photo that stalls the shared transition
// for a hundred milliseconds or more, so decode the destination ahead of time.
static void TiDraggablePrepareImageForDisplay(UIImageView *imageView)
{
    UIImage *image = imageView.image;
    if (image == nil || objc_getAssociatedObject(imageView, &TiDraggablePreparedImageKey) == image) return;
    objc_setAssociatedObject(imageView, &TiDraggablePreparedImageKey, image, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (@available(iOS 15.0, *))
    {
        [image prepareForDisplayWithCompletionHandler:^(UIImage *prepared) {
            if (prepared == nil) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                // Skip if the image view has since been given another image.
                if (imageView.image != image) return;
                objc_setAssociatedObject(imageView, &TiDraggablePreparedImageKey, prepared, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                imageView.image = prepared;
            });
        }];
    }
}

// Progress events arrive far less often than display frames, and the destination
// can move independently of the sheet (the scroll view pins its content below the
// status bar). Follow the presented photo on every native frame while tracking,
// using the latest travel JavaScript supplied.
@interface TiDraggableImageFollower : NSObject
@property (nonatomic, assign) CGFloat travel;
- (instancetype)initWithMover:(UIView *)mover destination:(UIView *)destination;
- (void)stop;
@end

@implementation TiDraggableImageFollower {
    NSPointerArray *_views;
    CADisplayLink *_displayLink;
}

- (instancetype)initWithMover:(UIView *)mover destination:(UIView *)destination
{
    self = [super init];
    if (self != nil)
    {
        _views = [[NSPointerArray weakObjectsPointerArray] retain];
        [_views addPointer:mover];
        [_views addPointer:destination];
        _displayLink = [[CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)] retain];
        [_displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    return self;
}

- (void)tick:(CADisplayLink *)displayLink
{
    UIView *mover = (UIView *)[_views pointerAtIndex:0];
    UIView *destination = (UIView *)[_views pointerAtIndex:1];
    if (mover.window == nil || mover.window != destination.window)
    {
        [self stop];
        return;
    }
    TiDraggableAlignSharedImage(mover, destination, self.travel);
}

- (void)stop
{
    CADisplayLink *displayLink = _displayLink;
    _displayLink = nil;
    [displayLink invalidate];
    [displayLink release];
}

- (void)dealloc
{
    [self stop];
    [_views release];
    [super dealloc];
}
@end

static char TiDraggableImageFollowerKey;

static void TiDraggableStopImageFollower(UIView *mover)
{
    if (mover == nil) return;
    [objc_getAssociatedObject(mover, &TiDraggableImageFollowerKey) stop];
    objc_setAssociatedObject(mover, &TiDraggableImageFollowerKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

@implementation TiDraggableModule

#pragma mark Internal

- (id)moduleGUID
{
	return @"e8c13998-8fa8-4cee-8078-353c27e84d19";
}

- (NSString*)moduleId
{
	return @"ti.draggable";
}

- (void)makeDraggable:(id)args
{
    ENSURE_UI_THREAD_1_ARG(args);

    TiViewProxy* proxy = nil;
    NSDictionary* options = nil;

    ENSURE_ARG_AT_INDEX(proxy, args, 0, TiViewProxy);
    ENSURE_ARG_OR_NIL_AT_INDEX(options, args, 1, NSDictionary);

    if (proxy)
    {
        TiDraggableGesture *gesture = [[TiDraggableGesture alloc] initWithProxy:proxy andOptions:options];
        [gesture release];
    }
}

- (void)setTouchRegions:(id)args
{
    ENSURE_UI_THREAD_1_ARG(args);

    TiViewProxy *proxy = nil;
    ENSURE_ARG_AT_INDEX(proxy, args, 0, TiViewProxy);
    id regionProxies = [args count] > 1 ? [args objectAtIndex:1] : nil;
    if (IS_NULL_OR_NIL(regionProxies))
    {
        TiDraggableSetTouchRegions([proxy view], nil);
        return;
    }
    ENSURE_TYPE(regionProxies, NSArray);

    NSMutableArray<UIView *> *regions = [NSMutableArray arrayWithCapacity:[regionProxies count]];
    for (id candidate in regionProxies)
    {
        ENSURE_TYPE(candidate, TiViewProxy);
        if (candidate == proxy)
        {
            [NSException raise:NSInvalidArgumentException format:@"Touch regions must be descendant views of the overlay"];
        }
        UIView *region = [(TiViewProxy *)candidate view];
        if (region != nil)
        {
            [regions addObject:region];
        }
    }
    TiDraggableSetTouchRegions([proxy view], regions);
}

// Convert through the presentation tree so an animated scroll view's bounds
// origin is included. Both layers must come from the same tree.
- (NSNumber *)updateSharedImageTransition:(id)args
{
    NSDictionary *options = nil;
    ENSURE_ARG_AT_INDEX(options, args, 0, NSDictionary);
    TiViewProxy *moverProxy = [options objectForKey:@"mover"];
    TiViewProxy *sourceProxy = [options objectForKey:@"source"];
    TiViewProxy *destinationProxy = [options objectForKey:@"destination"];
    TiViewProxy *viewportProxy = [options objectForKey:@"viewport"];
    ENSURE_TYPE(moverProxy, TiViewProxy);
    ENSURE_TYPE(sourceProxy, TiViewProxy);
    ENSURE_TYPE(destinationProxy, TiViewProxy);
    ENSURE_TYPE(viewportProxy, TiViewProxy);

    NSString *phase = [TiUtils stringValue:[options objectForKey:@"phase"]];
    CGFloat destinationOpacity = [TiUtils floatValue:[options objectForKey:@"destinationOpacity"] def:1.0f];
    CGFloat viewportOpacity = [TiUtils floatValue:[options objectForKey:@"viewportOpacity"] def:-1.0f];
    CGFloat requestedTravel = [TiUtils floatValue:[options objectForKey:@"travel"] def:0.0f];
    CGFloat travel = isfinite(requestedTravel) ? MAX(0.0, MIN(1.0, requestedTravel)) : 0.0;
    __block BOOL showingSource = NO;
    TiThreadPerformOnMainThread(^{
        UIView *mover = [moverProxy view];
        UIView *source = [sourceProxy view];
        UIView *destination = [destinationProxy view];
        UIView *viewport = [viewportProxy view];
        [UIView performWithoutAnimation:^{
            if ([phase isEqualToString:@"finish"])
            {
                TiDraggableStopImageFollower(mover);
                // Both views represent the same photo. Use the decoded source
                // image if the destination's regular loader is still pending.
                UIImageView *destinationImage = TiDraggableImageSubview(destination);
                if (destinationImage.image == nil)
                    destinationImage.image = TiDraggableImageSubview(source).image;
                destination.alpha = destinationOpacity;
                if (viewportOpacity >= 0.0) viewport.alpha = MIN(1.0, viewportOpacity);
                source.alpha = 0.0;
                mover.transform = CGAffineTransformIdentity;
                return;
            }
            if (![phase isEqualToString:@"track"] || mover.window == nil)
            {
                TiDraggableStopImageFollower(mover);
                destination.alpha = destinationOpacity;
                source.alpha = 1.0;
                mover.transform = CGAffineTransformIdentity;
                return;
            }

            TiDraggablePrepareImageForDisplay(TiDraggableImageSubview(destination));
            if (destination.window == mover.window && viewport.window == mover.window &&
                !CGRectIsEmpty(destination.bounds) && !CGRectIsEmpty(mover.bounds))
            {
                CGRect visiblePhoto = TiDraggableVisibleRect(destination, viewport);
                CALayer *visibleViewport = viewport.layer.presentationLayer ?: viewport.layer;
                if (!CGRectContainsRect(CGRectInset(visibleViewport.bounds, -1.0, -1.0), visiblePhoto))
                    return;

                TiDraggableAlignSharedImage(mover, destination, travel);
                TiDraggableImageFollower *follower = objc_getAssociatedObject(mover, &TiDraggableImageFollowerKey);
                if (follower == nil)
                {
                    follower = [[TiDraggableImageFollower alloc] initWithMover:mover destination:destination];
                    objc_setAssociatedObject(mover, &TiDraggableImageFollowerKey, follower, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                    [follower release];
                }
                follower.travel = travel;
            }

            // Keep a single image visible, including before the target lays out.
            destination.alpha = 0.0;
            if (viewportOpacity >= 0.0) viewport.alpha = MIN(1.0, viewportOpacity);
            source.alpha = 1.0;
            showingSource = YES;
        }];
    }, YES);
    return @(showingSource);
}

- (id)createProxy:(NSArray*)args forName:(NSString*)name context:(id<TiEvaluator>)context
{
    TiViewProxy* proxy = nil;

    // if ([name isEqualToString:@"createNavigationWindow"])
    // {
    //     proxy = [[[TiUIiOSNavWindowProxy alloc] _initWithPageContext:[self executionContext] args:args] autorelease];
    // }
    // else
    // {
        Ivar nameLookupIvar = class_getInstanceVariable([super class], "classNameLookup");
        CFMutableDictionaryRef cnLookup = (CFMutableDictionaryRef) object_getIvar(self, nameLookupIvar);
        Class resultClass = (Class) CFDictionaryGetValue(cnLookup, name);

        if (resultClass == NULL)
        {
            NSRange range = [name rangeOfString:@"create"];

            if (range.location == NSNotFound)
            {
                return nil;
            }

            NSString *className = [NSString stringWithFormat:@"Ti%@Proxy", [name substringFromIndex:range.location + 6]];

            resultClass = NSClassFromString(className);

            if (! [resultClass isSubclassOfClass:[TiViewProxy class]])
            {
                @throw [NSException exceptionWithName:@"ti.draggable"
                                               reason:[NSString stringWithFormat:@"invalid method (%@) passed to %@", name, [self class]]
                                             userInfo:nil];
            }

            CFDictionarySetValue(cnLookup, name, resultClass);
        }

        proxy = [[[resultClass alloc] _initWithPageContext:context args:args] autorelease];
    // }

    if (proxy)
    {
        NSDictionary* options = [proxy valueForKeyPath:@"draggableConfig"];

        TiDraggableGesture *gesture = [[TiDraggableGesture alloc] initWithProxy:proxy andOptions:options];
        [gesture release];
    }

    return proxy;
}

@end
