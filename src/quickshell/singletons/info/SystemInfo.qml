pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    property string username: Quickshell.env("USER") ? Quickshell.env("USER") : (Quickshell.env("LOGNAME") ? Quickshell.env("LOGNAME") : "user")
    property string desktopEnv: Quickshell.env("XDG_CURRENT_DESKTOP") ? Quickshell.env("XDG_CURRENT_DESKTOP") : (Quickshell.env("DESKTOP_SESSION") ? Quickshell.env("DESKTOP_SESSION") : "Unknown")
    property string shell: Quickshell.env("SHELL") ? Quickshell.env("SHELL") : "Unknown"

    property string hostname: ""
    property string avatarPath: ""
    property string osName: ""
    property string kernelVersion: ""
    property string uptime: ""
    property int uptimeSeconds: 0
    property real bootTime: 0
    property int uptimeConsumers: 0

    function registerUptime() {
        root.uptimeConsumers++;
    }

    function unregisterUptime() {
        root.uptimeConsumers = Math.max(0, root.uptimeConsumers - 1);
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.uptimeConsumers > 0
        triggeredOnStart: true
        onTriggered: uptimeFile.reload()
    }

    property string cpuModel: ""
    property int cpuCores: 0
    property real totalRamGb: 0.0

    property string gpuModel: ""
    property string diskModel: ""
    property real diskTotalGb: 0.0
    property real diskUsedGb: 0.0
    property int diskPercent: 0

    property bool isDesktop: true
    property bool hasBatSupply: true

    Connections {
        target: Config
        function onSettingsLoaded() {
            root.refreshAvatar();
        }
    }

    function refreshAvatar() {
        let cropped = Caching.getCacheDir("avatar") + "/avatar_cropped.png";
        let cfgAvatar = Config.peekSetting("general.avatarPath", "") || "";
        avatarProc.command = [
            "bash", "-c",
            "cropped_avatar=\"$1\"; cfg_avatar=\"$2\"; avatar=\"\"; " +
            "if [ -f \"$cropped_avatar\" ]; then avatar=\"$cropped_avatar\"; " +
            "elif [ -n \"$cfg_avatar\" ] && [ -f \"$cfg_avatar\" ]; then avatar=\"$cfg_avatar\"; " +
            "else for a in \"$HOME/.face\" \"$HOME/.face.icon\" \"/var/lib/AccountsService/icons/$USER\"; do " +
            "if [ -f \"$a\" ]; then avatar=\"$a\"; break; fi; done; fi; " +
            "printf '%s' \"$avatar\"",
            "_", cropped, cfgAvatar
        ];
        avatarProc.running = false;
        avatarProc.running = true;
    }

    function fetch() {
        osReleaseFile.reload();
        kernelFile.reload();
        hostnameFile.reload();
        cpuFile.reload();
        memFile.reload();
        uptimeFile.reload();
        chassisFile.reload();

        root.refreshAvatar();
        hwProc.running = false;
        hwProc.running = true;

        return {
            "username": root.username,
            "hostname": root.hostname,
            "avatarPath": root.avatarPath,
            "osName": root.osName,
            "kernelVersion": root.kernelVersion,
            "uptime": root.uptime,
            "uptimeSeconds": root.uptimeSeconds,
            "cpuModel": root.cpuModel,
            "cpuCores": root.cpuCores,
            "totalRamGb": root.totalRamGb,
            "gpuModel": root.gpuModel,
            "desktopEnv": root.desktopEnv,
            "shell": root.shell,
            "diskModel": root.diskModel,
            "diskTotalGb": root.diskTotalGb,
            "diskUsedGb": root.diskUsedGb,
            "diskPercent": root.diskPercent,
            "isDesktop": root.isDesktop
        };
    }

    Component.onCompleted: {
        root.fetch();
    }

    FileView {
        id: chassisFile
        path: "/sys/class/dmi/id/chassis_type"
        onLoaded: {
            let txt = text();
            if (txt) {
                let code = parseInt(txt.trim());
                let laptopCodes = [8, 9, 10, 11, 14, 30, 31, 32];
                if (laptopCodes.indexOf(code) !== -1) {
                    root.isDesktop = false;
                }
            }
        }
    }

    function parseOsReleaseValue(raw) {
        let val = raw.trim();
        if (val.length >= 2 && val[0] === "\"" && val[val.length - 1] === "\"") {
            return val.slice(1, -1).replace(/\\(["\\$`])/g, "$1");
        }
        if (val.length >= 2 && val[0] === "'" && val[val.length - 1] === "'") {
            return val.slice(1, -1);
        }
        return val;
    }

    FileView {
        id: osReleaseFile
        path: "/etc/os-release"
        onLoaded: {
            let txt = text();
            if (!txt) return;
            let pretty = "";
            let name = "";
            let lines = txt.split(/\r?\n/);
            for (let i = 0; i < lines.length; i++) {
                let line = lines[i].trim();
                if (!line || line.startsWith("#")) continue;
                if (line.startsWith("PRETTY_NAME=")) {
                    pretty = root.parseOsReleaseValue(line.slice("PRETTY_NAME=".length));
                } else if (line.startsWith("NAME=")) {
                    name = root.parseOsReleaseValue(line.slice("NAME=".length));
                }
            }
            if (pretty || name) {
                root.osName = pretty || name;
            }
        }
    }

    FileView {
        id: kernelFile
        path: "/proc/sys/kernel/osrelease"
        onLoaded: {
            let txt = text();
            if (txt) root.kernelVersion = txt.trim();
        }
    }

    FileView {
        id: hostnameFile
        path: "/etc/hostname"
        onLoaded: {
            let txt = text();
            if (txt) root.hostname = txt.trim();
        }
    }

    FileView {
        id: cpuFile
        path: "/proc/cpuinfo"
        onLoaded: {
            let txt = text();
            if (!txt) return;
            let lines = txt.split("\n");
            let count = 0;
            let model = "";
            for (let i = 0; i < lines.length; i++) {
                let line = lines[i];
                if (line.startsWith("model name")) {
                    count++;
                    if (!model) {
                        let parts = line.split(":");
                        if (parts.length > 1) model = parts[1].trim();
                    }
                }
            }
            root.cpuModel = model;
            root.cpuCores = count;
        }
    }

    FileView {
        id: memFile
        path: "/proc/meminfo"
        onLoaded: {
            let txt = text();
            if (!txt) return;
            let lines = txt.split("\n");
            for (let i = 0; i < lines.length; i++) {
                let line = lines[i];
                if (line.startsWith("MemTotal:")) {
                    let parts = line.split(/\s+/);
                    if (parts.length >= 2) {
                        let kb = parseInt(parts[1]);
                        root.totalRamGb = parseFloat((kb / 1048576).toFixed(1));
                    }
                    break;
                }
            }
        }
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        onLoaded: {
            let txt = text();
            if (!txt) return;
            let parts = txt.trim().split(/\s+/);
            if (parts.length > 0) {
                let sec = Math.floor(parseFloat(parts[0]));
                root.uptimeSeconds = sec;
                root.bootTime = Date.now() - sec * 1000;
                let d = Math.floor(sec / 86400);
                let h = Math.floor((sec % 86400) / 3600);
                let m = Math.floor((sec % 3600) / 60);
                let res = "";
                if (d > 0) res += d + "d ";
                if (h > 0 || d > 0) res += h + "h ";
                res += m + "m";
                root.uptime = res.trim();
            }
        }
    }

    Process {
        id: hwProc
        running: false
        command: [
            "bash",
            "-c",
            "gpus=(); " +
            "for d in /sys/bus/pci/devices/*; do " +
                "[ -f \"$d/class\" ] || continue; " +
                "c=$(cat \"$d/class\" 2>/dev/null); " +
                "if [[ \"$c\" =~ ^0x03 ]]; then " +
                    "m=\"\"; v=\"\"; " +
                    "if command -v udevadm >/dev/null 2>&1; then " +
                        "v=$(udevadm info -p \"$d\" 2>/dev/null | grep -E '^E: ID_VENDOR_FROM_DATABASE=' | cut -d'=' -f2-); " +
                        "m=$(udevadm info -p \"$d\" 2>/dev/null | grep -E '^E: ID_MODEL_FROM_DATABASE=' | cut -d'=' -f2-); " +
                    "elif [ -f \"/run/udev/data/+pci:${d##*/}\" ]; then " +
                        "v=$(grep -E '^E:ID_VENDOR_FROM_DATABASE=' \"/run/udev/data/+pci:${d##*/}\" 2>/dev/null | cut -d'=' -f2-); " +
                        "m=$(grep -E '^E:ID_MODEL_FROM_DATABASE=' \"/run/udev/data/+pci:${d##*/}\" 2>/dev/null | cut -d'=' -f2-); " +
                    "fi; " +
                    "name=\"\"; " +
                    "if [ -n \"$m\" ]; then " +
                        "b=$(echo \"$m\" | sed -nE 's/.*\\[(.*)\\].*/\\1/p'); " +
                        "cm=\"${b:-$m}\"; " +
                        "vc=\"\"; " +
                        "echo \"$v\" | grep -qi 'nvidia' && vc='NVIDIA'; " +
                        "echo \"$v\" | grep -qiE '\\b(amd|ati)\\b|advanced micro' && vc='AMD'; " +
                        "echo \"$v\" | grep -qi 'intel' && vc='Intel'; " +
                        "[ -n \"$vc\" ] && ! echo \"$cm\" | grep -qi \"$vc\" && name=\"$vc $cm\" || name=\"$cm\"; " +
                    "fi; " +
                    "if [ -z \"$name\" ] && [ -L \"$d/driver\" ]; then " +
                        "name=\"GPU ($(basename \"$(readlink \"$d/driver\")\"))\"; " +
                    "fi; " +
                    "[ -n \"$name\" ] && gpus+=(\"$name\"); " +
                "fi; " +
            "done; " +
            "if [ ${#gpus[@]} -eq 0 ] && command -v lspci >/dev/null 2>&1; then " +
                "while IFS= read -r l; do " +
                    "[ -n \"$l\" ] && gpus+=(\"$(echo \"$l\" | sed -E 's/ \\(rev [0-9a-fA-F]+\\)//g' | xargs)\"); " +
                "done < <(lspci 2>/dev/null | grep -iE 'vga|3d|display' | cut -d':' -f3-); " +
            "fi; " +
            "gpu=\"\"; seen=(); " +
            "for g in \"${gpus[@]}\"; do " +
                "g=$(echo \"$g\" | tr '|' '/' | xargs); " +
                "[ -z \"$g\" ] && continue; " +
                "al=0; " +
                "for s in \"${seen[@]}\"; do [ \"$s\" = \"$g\" ] && al=1 && break; done; " +
                "if [ $al -eq 0 ]; then " +
                    "seen+=(\"$g\"); " +
                    "[ -z \"$gpu\" ] && gpu=\"$g\" || gpu=\"$gpu / $g\"; " +
                "fi; " +
            "done; " +
            "[ -z \"$gpu\" ] && gpu=\"Unknown GPU\"; " +
            "disk_mod=$(lsblk -d -n -o MODEL 2>/dev/null | grep -v '^$' | head -n1); " +
            "[ -z \"$disk_mod\" ] && disk_mod=\"Generic Drive\"; " +
            "df_out=$(df -B1 / 2>/dev/null | awk 'NR==2 {print $2\"|\"$3\"|\"$5}'); " +
            "has_battery=0; " +
            "for p in /sys/class/power_supply/*; do " +
                "if [ -f \"$p/type\" ] && grep -qi 'Battery' \"$p/type\" 2>/dev/null; then " +
                    "if [ -f \"$p/scope\" ] && grep -qi 'Device' \"$p/scope\" 2>/dev/null; then continue; fi; " +
                    "has_battery=1; break; " +
                "fi; " +
            "done; " +
            "bat_named=0; compgen -G '/sys/class/power_supply/BAT*' >/dev/null && bat_named=1; " +
            "echo \"$gpu|$disk_mod|$df_out|$has_battery|$bat_named\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text ? this.text.trim() : "";
                if (!txt) return;
                let p = txt.split("|");
                if (p.length >= 6) {
                    root.gpuModel = p[0];
                    root.diskModel = p[1];
                    root.diskTotalGb = parseFloat((parseInt(p[2]) / 1073741824).toFixed(1));
                    root.diskUsedGb = parseFloat((parseInt(p[3]) / 1073741824).toFixed(1));
                    root.diskPercent = parseInt(p[4].replace("%", ""));
                    if (p[5] === "1") {
                        root.isDesktop = false;
                    }
                    if (p.length >= 7) {
                        root.hasBatSupply = p[6] === "1";
                    }
                }
            }
        }
    }

    Process {
        id: avatarProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.avatarPath = this.text ? this.text.trim() : "";
            }
        }
    }
}
