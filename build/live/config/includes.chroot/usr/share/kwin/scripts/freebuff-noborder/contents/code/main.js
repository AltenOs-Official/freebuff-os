// Remove the window decoration from the Freebuff shell.
//
// Qt asks for a frameless window, and the image carries noborder rules for the
// app_id, the interpreter name and the window title, yet runs #18 to #21 still
// showed a "Freebuff Shell" title bar. On Wayland the compositor decides the
// decoration, so this script uses KWin's own window model instead of rule
// matching: noBorder is a read-write property of KWin::Window.
//
// The shell is a desktop surface, not an application window, so it also stays
// below the terminal and out of the task switcher.
//
// Every print() call goes to KWin's log. freebuff-session sends KWin's output to
// $XDG_RUNTIME_DIR/freebuff-kwin.log.

function isShell(w) {
    if (!w) {
        return false;
    }
    if (w.caption === "Freebuff Shell") {
        return true;
    }
    if (w.resourceName === "freebuff-shell") {
        return true;
    }
    return w.desktopFileName === "freebuff-shell";
}

function undecorate(w) {
    if (!isShell(w)) {
        return;
    }
    print("freebuff-noborder: matching window caption=" + w.caption +
          " resourceName=" + w.resourceName +
          " desktopFileName=" + w.desktopFileName +
          " noBorder=" + w.noBorder);
    w.noBorder = true;
    w.keepBelow = true;
    w.skipTaskbar = true;
    w.skipPager = true;
    w.skipSwitcher = true;
}

// A window that exists before this script loads is not announced again.
var existing = workspace ? workspace.stackingOrder : null;
if (existing && existing.length) {
    for (var i = 0; i < existing.length; ++i) {
        undecorate(existing[i]);
    }
}

workspace.windowAdded.connect(undecorate);
