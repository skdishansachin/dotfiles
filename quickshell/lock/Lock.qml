import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Session locker, triggered over IPC: `qs ipc call locker lock`.
// There is deliberately no unlock IPC function; only a successful
// PAM authentication (via LockContext) can unlock.
Scope {
    id: root

    // The id must not be `context`: inside LockSurface, `context: context`
    // would resolve the right-hand side to the instance's own property and
    // create a binding loop.
    LockContext {
        id: lockContext

        onUnlocked: {
            lock.locked = false;
            lockContext.reset();
        }
    }

    WlSessionLock {
        id: lock

        // Quickshell reloads the shell on file changes by default. A reload
        // while locked destroys the lock and leaves the compositor showing a
        // solid, uninteractable screen, so pause watching until unlocked.
        onLockedChanged: Quickshell.watchFiles = !locked

        WlSessionLockSurface {
            color: "#000000"

            LockSurface {
                anchors.fill: parent
                context: lockContext
            }
        }
    }

    IpcHandler {
        target: "locker"

        // Quickshell 0.3 requires explicit types for IPC registration.
        function lock(): void {
            if (lock.locked)
                return;

            lockContext.reset();
            lock.locked = true;
        }
    }
}
