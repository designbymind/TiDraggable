// Isolated Titanium runtime regression; no DateMaps data or navigation required.
exports.run = function () {
 var Draggable = require('ti.draggable');
 var window = Ti.UI.createWindow({ backgroundColor: '#173D46' });
 var host = Ti.UI.createView({ width: Ti.UI.FILL, height: Ti.UI.FILL });
 var follower = Ti.UI.createButton({ title: 'Search Here', top: 288, width: 150, height: 40, zIndex: 1 });
 var sheet = Draggable.createView({ top: 640, left: 0, right: 0, height: 800, zIndex: 2, backgroundColor: '#325C69', draggableConfig: {
  axis: 'y', detents: { expanded: 0, middle: 340, collapsed: 640 }, initialDetent: 'collapsed', detentDuration: .65,
  detentDamping: .85, followers: [{ view: follower, attachUntil: 'middle', offset: -12, fadeBetween: ['middle', 'expanded'], bringToFront: false }]
 } });
 host.add(follower); host.add(sheet); window.add(host);
 var results = [], timers = [], disposed = false;
 function later(fn, ms) { timers.push(setTimeout(function () { if (!disposed) fn(); }, ms)); }
 function assertPosition(name, expected) {
  var actual = follower.rect.y;
  var result = { name: name, expected: expected, actual: actual, pass: Math.abs(actual - expected) < 1 };
  results.push(result); Ti.API.warn('[FollowerHandoff] ' + JSON.stringify(result));
 }
 function reflow() {
  host.width = Math.max(100, window.rect.width - 1);
  later(function () { host.width = Ti.UI.FILL; }, 20);
 }
 function willChange(event) { follower.visible = event.detent !== 'expanded'; }
 sheet.addEventListener('detentwillchange', willChange);
 window.addEventListener('open', function () {
  later(function () {
   sheet.draggable.setDetent('expanded', { animated: false });
   later(function () {
    sheet.draggable.setDetent('collapsed', { animated: true });
    later(reflow, 80);
    later(function () { assertPosition('during-collapse-after-parent-layout', 588); }, 200);
    later(function () { assertPosition('collapsed-after-animation-removal', 588); }, 750);
    later(function () {
     sheet.draggable.setDetent('expanded', { animated: true });
     later(function () {
      sheet.draggable.setDetent('collapsed', { animated: true });
      later(reflow, 80);
      later(function () { assertPosition('retarget-after-parent-layout', 588); }, 220);
      later(function () {
       assertPosition('retarget-settled', 588);
       Ti.API.warn('[FollowerHandoff] COMPLETE ' + JSON.stringify({ pass: results.every(function (r) { return r.pass; }), results: results }));
      }, 800);
     }, 180);
    }, 950);
   }, 250);
  }, 350);
 });
 window.addEventListener('close', function () { disposed = true; timers.forEach(clearTimeout); sheet.removeEventListener('detentwillchange', willChange); sheet.draggable.setConfig('followers', null); sheet.draggable.removeGesture(); });
 window.open();
 return window;
};
