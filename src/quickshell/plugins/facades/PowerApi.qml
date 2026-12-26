import QtQuick
import Quickshell
import "../../"

QtObject {
    function run(script) {
        Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/" + script]);
    }

    function lock() { run("lock.sh"); }
    function suspend() { run("system/suspend.sh"); }
    function reboot() { run("system/reboot.sh"); }
    function poweroff() { run("system/poweroff.sh"); }
    function logout() { run("system/exit.sh"); }
}
