# [TiDraggable](https://github.com/designbymind/TiDraggable) - Native Draggable Views

An enhanced fork of the original [TiDraggable](https://github.com/pec1985/TiDraggable) module by [Pedro](http://twitter.com/pecdev) [Enrique](https://github.com/pec1985), allows for simple creation of "draggable" views.

## Installation

In your `tiapp.xml` file add the following to the `modules` node:

	<module version="4.14.0">ti.draggable</module>

## Usage

Version 4.14.0 adds `scrollHandoff.preserveTopEdgeEffect` (default `false`). Set it to `true` to keep UIKit's existing top edge effect visibility during sheet dragging and settling, including behind sticky section headers. An originally hidden effect stays hidden. Existing consumers retain temporary suppression when the option is omitted.

Version 4.10.0 adds opt-in button dragging on external drag surfaces with `allowButtonDrags: true`. It includes native motion participants, follower trajectory/layout corrections, and the scroll-content improvements below. See the root README for the complete API and examples.

Version 4.6.0 adds opt-in scroll-momentum suppression, per-detent scrolling policies, and collapsed pull resistance with native spring-back. See the [root README](../README.md) for the complete configuration, existing detent progress and follower-view APIs, and a runnable bottom-sheet example.

The table's adjusted top offset is maintained through native settling and the final safe-area layout updates. This also works without progress listeners and during programmatic moves that do not request progress events.

On iOS 26 and newer, unless `scrollHandoff.preserveTopEdgeEffect` is `true`, the native top edge effect is temporarily hidden during sheet movement and restored to its prior visibility after layout settles. The existing bounds-based inset correction remains in use; rows and headers are not individually animated.

Version 4.7.0 adds optional `scrollHandoff.topSpring`: a bounded lift above that boundary, then a return to the exact same resting position. Configure `enabled`, `maxDistance` (points), `duration` (seconds) and `damping` independently of the sheet's detent spring. It is disabled by default; see the root README for the full configuration and lifecycle behavior.

The new options preserve existing behavior when omitted. This iOS package requires Titanium SDK 13.2.0.GA or newer.

```javascript
var Draggable = require('ti.draggable'),
    mainWindow = Ti.UI.createWindow({
        backgroundColor : 'white'
    }),
    draggableView = Draggable.createView({
        width : 100,
        height : 100,
        backgroundColor : 'black'
    });

mainWindow.add(draggableView);
mainWindow.open();
```

## Credits & Notes

The work is largely based on [Pedro](http://twitter.com/pecdev) [Enrique's](https://github.com/pec1985) [TiDraggable](https://github.com/pec1985/TiDraggable) module license under the MIT (V2) license.

## Native motion participants (iOS 4.8.0+)

`view.draggable.addMotionParticipant(participant)` registers a weak native participant; the application must retain its proxy. `removeMotionParticipant(participant)` unregisters it. `synchronizeMotionParticipant(participant)` reapplies the current position or remaining active trajectory. These calls must run on the main thread. Removing the gesture disconnects all participants. Existing followers and sheets without participants retain their current behavior.

This is a native extension contract, not a JavaScript animation callback. A participant implements `tiDraggableMotion:(NSDictionary *)motion`. Each message supplies `driver`, `sheet`, and `phase`: `attach`, `update`, `animate`, `settle`, or `detach`. Position updates include `top` in the sheet's parent coordinates. `animate` also supplies sampled `tops`, normalized `keyTimes`, and the actual native `CAAnimation` timing object. Map these values into your own layer animations, preserving timingFunction, duration, beginTime (converted from the sheet layer), speed and timeOffset. A zero beginTime joins the same pending Core Animation transaction. Clear owned animations on update, settle and detach. Interruption/retargeting starts from the sheet's visible position.

For Ti.SearchSurface 0.2.0+, simply supply `motionDriver: sheet.draggable` to `coordinator.attach(...)`; SearchSurface registers and unregisters itself. Neither module has a link-time dependency on the other. No search UI or navigation-bar behavior is added to Draggable itself.

## Optional external drag surfaces (iOS 4.9.0+)

`view.draggable.addDragSurface({ view: externalView, allowUnfocusedTextInput: false })` adds an independent vertical pan recognizer to a view outside the sheet's ancestor/descendant chain. It feeds the existing native sheet handler; detents, followers, motion participants and release springs remain owned by that handler. `removeDragSurface(externalView)` unregisters it; removing the main gesture unregisters all external surfaces. Registrations use weak view keys and recognizers are explicitly invalidated during teardown.

The surface respects the driver's existing `enabled` setting and rejects horizontal motion, UIControl buttons/scopes and first-responder text editing. Text input is excluded by default. Set `allowUnfocusedTextInput: true` only when a nonediting field should also permit a vertical sheet drag; focus/text selection still disables the whole surface. Normal taps are not delayed; touches are cancelled only after a vertical pan is recognized. The main sheet recognizer's existing scroll policy is unchanged.

For Ti.SearchSurface 0.3.0+, use its `dragSurfaceEnabled: true` attach option alongside `motionDriver: sheet.draggable`. It handles registration and cleanup automatically. Neither module links against the other.

The UIKit policy regression executable is in `ios/tests/drag_surface_test.m`; compile it with `ios/Classes/TiDraggableDragSurface.m` for the iOS simulator, then run it through `xcrun simctl spawn <simulator-id> <executable>`. Actual touch/keyboard/selection feel requires simulator or device interaction testing in addition to these policy checks.


### Follower animation correction (iOS 4.9.1)

Follower position and opacity now follow the sheet's actual native spring trajectory. `attachUntil` remains clamped during skipped-detent transitions and rapid interruptions, rather than independently springing between follower endpoints. Existing follower configuration and final positions are unchanged. No JavaScript animation loop is required.


### Follower layout handoff correction (iOS 4.9.2)

Sheet and follower target layout positions are persisted when the native spring starts, before a Titanium relayout can restore the previous interactive position. Interrupted releases preserve the visible follower position, and superseded completion callbacks cannot settle an older detent. The existing `attachUntil` clamp and native trajectory mapping remain unchanged.

`ios/tests/follower_handoff.js` (relative to the repository root) is an isolated Titanium runtime fixture. Call its exported `run()` from a test app to exercise parent relayout during collapse and an interrupted release; it reports `[FollowerHandoff]` results without using application data.

## Overlay touch regions (iOS 4.11.0+)

Use `Draggable.setTouchRegions(overlay, [card, actionButton])` on an overlay above interactive content. The overlay keeps its frame. Touches outside the supplied views' current bounds pass through to the views underneath. Touches inside use the overlay's normal hit testing and gestures. Regions must be descendant views of the overlay. Hidden and detached regions are ignored.

Pass `null` as the second argument to restore normal hit testing (including on teardown), or pass an empty array to pass through all touches. Existing touches keep their original target.

## Button drag surfaces (4.10.0)

`view.draggable.addDragSurface({ view: externalView, allowUnfocusedTextInput: true, allowButtonDrags: true })` opts buttons into vertical sheet dragging. The default is `false`. Button taps are delivered on release; a recognized vertical pan cancels the button action. Button tap/hold recognizers yield to vertical intent. Sliders, switches, segmented controls, horizontal motion, first-responder editing and the driver's existing enabled/keyboard locks remain excluded. Removing the surface removes the owned recognizer and its gesture dependencies.
