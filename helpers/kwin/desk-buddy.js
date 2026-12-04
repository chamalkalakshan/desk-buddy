// KWin script for desk-buddy (KDE Plasma 6). Loaded by helpers/kwin-watch.
// Tells the buddy whether the current virtual desktop is free for it:
//   empty     - no normal window on this desktop, or only one that leaves the
//               left part of the screen free (the buddy then parks beside it)
//   loneLeft  - left edge (px, from the screen's left) of that one window, else -1
// Sent over D-Bus to helpers/kwin-watch, which prints it for the buddy.
const SERVICE = "io.github.chamalkalakshan.DeskBuddy";
const FREE_LEFT = 300;   // the lone window must start at least this far from the left edge

function onThisDesktop(w) {
    if (!w.normalWindow || w.minimized || w.skipTaskbar) return false;
    if (w.onAllDesktops) return true;
    return w.desktops.indexOf(workspace.currentDesktop) >= 0;
}

function report() {
    const wins = workspace.windowList().filter(onThisDesktop);
    let empty = wins.length === 0;
    let loneLeft = -1;
    if (wins.length === 1 && !wins[0].fullScreen) {
        const area = workspace.clientArea(KWin.FullScreenArea, wins[0].output, workspace.currentDesktop);
        const x = wins[0].frameGeometry.x - area.x;
        if (x >= FREE_LEFT) { empty = true; loneLeft = Math.round(x); }
    }
    callDBus(SERVICE, "/", SERVICE, "Report",
             JSON.stringify({ empty: empty, loneLeft: loneLeft, windows: wins.length }));
}

// Many changes come in bursts (a window moving); report once they settle.
// (Without QTimer in this KWin, report straight away; kwin-watch drops repeats.)
let soon = report;
if (typeof QTimer !== "undefined") {
    const timer = new QTimer();
    timer.singleShot = true;
    timer.interval = 120;
    timer.timeout.connect(report);
    soon = function () { timer.start(); };
}

function watch(w) {
    w.minimizedChanged.connect(soon);
    w.frameGeometryChanged.connect(soon);
    w.desktopsChanged.connect(soon);
    w.fullScreenChanged.connect(soon);
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(function (w) { watch(w); soon(); });
workspace.windowRemoved.connect(soon);
workspace.currentDesktopChanged.connect(soon);
report();
