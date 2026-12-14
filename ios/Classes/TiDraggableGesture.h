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

#import <UIKit/UIKit.h>
#import "TiUtils.h"
#import "TiUIView.h"
#import "TiViewProxy.h"
#import "TiDraggableDragSurface.h"

void TiDraggableSetTouchRegions(UIView *view, NSArray<UIView *> *regions);

@interface TiDraggableGesture : TiProxy<TiProxyObserver, UIGestureRecognizerDelegate, TiAnimationDelegate, TiDraggableDragSurfaceTarget>
{
    NSHashTable *_motionParticipants;
    NSMapTable *_dragSurfaces;
    UIPanGestureRecognizer *_activePan;
    CGPoint touchStart;
    CGPoint touchStartCenter;
    CGPoint touchEnd;
    CGFloat _collapsedPullDistance;
    UIScrollView *_coordinatedScrollView;
    UIScrollView *_observedScrollView;
    BOOL _gestureBeganInCoordinatedScrollView;
    BOOL _isPinningScrollView;
    BOOL _isSuppressingScrollMomentum;
    BOOL _managesScrollEnabled;
    BOOL _originalScrollEnabled;
    BOOL _scrollingDisabledForDetent;
    NSString *_scrollPolicyDetentName;
    NSString *_scrollPolicyTargetDetentName;
    NSInteger _verticalPanOwner;
    BOOL _didApplyInitialDetent;
    NSMutableSet *_passThroughFollowerViews;
    NSMutableDictionary *_lastDetentProgressValues;
    CADisplayLink *_detentProgressDisplayLink;
    CADisplayLink *_scrollTopDisplayLink;
    BOOL _scrollTopAwaitingLayout;
    NSUInteger _scrollTopStableFrames;
    CGFloat _scrollTopLastInset;
    CGFloat _scrollTopBoundary;
    BOOL _scrollTopSynchronized;
    BOOL _scrollTopHasOverride;
    CGFloat _scrollTopSynchronizedOffset;
    CFTimeInterval _scrollTopSpringEndTime;
    UIScrollView *_edgeEffectScrollView;
    BOOL _edgeEffectWasHidden;
    NSUInteger _detentProgressTrackingGeneration;
}

- (BOOL)supportsButtonDragSurfaces; // Native coordinator capability; no module linking required.
- (void)addDragSurface:(id)args;
- (void)removeDragSurface:(id)args;

- (void)addMotionParticipant:(id)args;
- (void)removeMotionParticipant:(id)args;
- (void)synchronizeMotionParticipant:(id)args;

- (id)initWithProxy:(TiViewProxy*)proxy andOptions:(NSDictionary*)options;

@property (nonatomic, assign) TiViewProxy* proxy;
@property (nonatomic, retain) UIGestureRecognizer* gesture;

typedef void (^CallbackBlock)(void);

@end
