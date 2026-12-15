import QtQuick
import Quickshell
import Quickshell.Services.Pam

// Shared lock state for every screen surface. All surfaces bind to the
// same currentText so typing works regardless of which surface has
// keyboard focus.
Scope {
    id: root

    signal unlocked()

    property string currentText: ""
    property bool unlockInProgress: false

    // Set whenever an attempt is rejected. The surface only reacts with a
    // shake and a red flash; there is deliberately no message on screen.
    property bool showFailure: false

    // Clear the failure state once the user starts typing again.
    onCurrentTextChanged: {
        if (currentText !== "")
            showFailure = false;
    }

    function reset() {
        currentText = "";
        unlockInProgress = false;
        showFailure = false;
    }

    function tryUnlock() {
        if (currentText === "" || unlockInProgress)
            return;

        root.unlockInProgress = true;

        // start() returns false when PAM could not begin at all, e.g. a
        // missing config file. Without this the prompt would just stay
        // disabled forever with no feedback.
        if (!pam.start()) {
            root.unlockInProgress = false;
            root.showFailure = true;
        }
    }

    PamContext {
        id: pam

        // Repo-local PAM config (pam/password.conf), resolved relative to
        // this file, so no root access to /etc/pam.d is needed.
        configDirectory: "pam"
        config: "password.conf"

        // pam_unix asks for a response to its password prompt.
        onPamMessage: {
            if (this.responseRequired)
                this.respond(root.currentText);
        }

        onCompleted: result => {
            if (result == PamResult.Success) {
                root.unlocked();
            } else {
                root.currentText = "";
                root.showFailure = true;
            }

            root.unlockInProgress = false;
        }
    }
}
