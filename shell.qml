// desk-buddy: a small interactive creature that lives on your desktop (Pet.qml).
// This file only hosts it: it works out which desktop is running (niri, KDE
// Plasma or Hyprland), reads the colours to match, and keeps a few system
// readings the buddy reacts to (CPU, RAM, temperature, battery, GPU power).
// Readings only run while the buddy is out.
// Start: qs -c desk-buddy        Stop: stop that process
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    // ---------- Which desktop ----------
    readonly property bool niri: !!Quickshell.env("NIRI_SOCKET")
    readonly property bool kde: !niri && /KDE/i.test(Quickshell.env("XDG_CURRENT_DESKTOP") || "")
    readonly property bool hypr: !niri && !kde
    // the buddy keeps its position, the lines it said and the lock state here
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/desk-buddy"
    // DESK_BUDDY_PREVIEW=1: shown above windows, for trying settings out
    readonly property bool preview: Quickshell.env("DESK_BUDDY_PREVIEW") === "1"

    // ---------- Colours ----------
    // niri: Noctalia's palette (helpers/noctalia-colors), KDE: the Plasma colour
    // scheme (written by helpers/kwin-watch), Hyprland: Caelestia's scheme.
    property var c: ({})
    function col(name, fallback) { return c[name] ? "#" + c[name] : fallback }
    readonly property color surface: col("surface", "#131317")
    readonly property color fg: col("onSurface", "#e5e1e7")
    readonly property color primary: col("primary", "#c3c0ff")
    readonly property color secondary: col("secondary", "#c6c4dd")
    readonly property color tertiary: col("tertiary", "#e9b9d3")
    FileView {
        path: root.niri ? root.stateDir + "/noctalia-scheme.json"
            : root.kde ? root.stateDir + "/kde-scheme.json"
            : Quickshell.env("HOME") + "/.local/state/caelestia/scheme.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.c = JSON.parse(text()).colours ?? {} } catch (e) {}
        }
    }

    // ---------- Readings (only while the buddy is out) ----------
    readonly property bool awake: pet.enabled && !pet.locked && (pet.emptyWs || !pet.onlyOnEmptyWorkspace || preview)
    onAwakeChanged: if (awake) lastCpu = null

    property real cpu: 0
    property real ram: 0
    property var lastCpu: null
    FileView { id: statFile; path: "/proc/stat"; blockLoading: true }
    FileView { id: memFile; path: "/proc/meminfo"; blockLoading: true }

    // CPU temperature: x86_pkg_temp on Intel laptops, otherwise k10temp / zenpower / coretemp
    property real cpuTemp: 0          // °C, 0 = unknown
    property string cpuTempPath: ""
    Process {
        running: true
        command: ["sh", "-c", "for z in /sys/class/thermal/thermal_zone*; do [ \"$(cat $z/type 2>/dev/null)\" = x86_pkg_temp ] && echo $z/temp && exit; done; "
            + "for h in /sys/class/hwmon/hwmon*; do case \"$(cat $h/name 2>/dev/null)\" in k10temp|zenpower|coretemp) echo $h/temp1_input; exit;; esac; done"]
        stdout: StdioCollector { onStreamFinished: root.cpuTempPath = text.trim() }
    }
    FileView { id: tempFile; path: root.cpuTempPath; blockLoading: true; printErrors: false }

    Timer {
        interval: 2000; running: root.awake; repeat: true; triggeredOnStart: true
        onTriggered: {
            if (root.cpuTempPath) {
                tempFile.reload();
                const t = parseInt(tempFile.text());
                if (!isNaN(t)) root.cpuTemp = t / 1000;
            }
            statFile.reload();
            const f = statFile.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + (f[4] || 0);
            const total = f.reduce((a, b) => a + b, 0);
            if (root.lastCpu) {
                const dt = total - root.lastCpu.total;
                if (dt > 0) root.cpu = Math.max(0, Math.min(1, 1 - (idle - root.lastCpu.idle) / dt));
            }
            root.lastCpu = { idle, total };
            memFile.reload();
            const m = {};
            for (const line of memFile.text().split("\n")) {
                const p = line.split(/:\s+/);
                if (p.length === 2) m[p[0]] = parseInt(p[1]);
            }
            if (m.MemTotal) root.ram = (m.MemTotal - m.MemAvailable) / m.MemTotal;
        }
    }

    // Battery: found once at start; stays "" on a desktop PC (the buddy is then always lively)
    property string batPath: ""
    property int batPct: 0
    property string batStatus: ""
    Process {
        running: true
        command: ["sh", "-c", "for b in /sys/class/power_supply/BAT*; do [ -e $b/capacity ] && echo $b/ && break; done"]
        stdout: StdioCollector { onStreamFinished: root.batPath = text.trim() }
    }
    FileView { id: fCap; path: root.batPath ? root.batPath + "capacity" : ""; blockLoading: true; printErrors: false }
    FileView { id: fStat; path: root.batPath ? root.batPath + "status" : ""; blockLoading: true; printErrors: false }
    Timer {
        // also once at start, so the buddy knows it is on a laptop before it first comes out
        interval: 10000; running: root.batPath !== "" && (root.awake || root.batPct === 0); repeat: true; triggeredOnStart: true
        onTriggered: {
            fCap.reload(); fStat.reload();
            root.batPct = parseInt(fCap.text()) || 0;
            root.batStatus = fStat.text().trim();
        }
    }

    // GPU power (Nvidia only): one long-running nvidia-smi while the buddy is out
    property real gpuWatts: -1        // -1 = unknown
    property real gpuWattsMax: 250
    property bool gpuOk: true
    property real gpuStarted: 0
    Timer { id: gpuBack; onTriggered: root.gpuOk = true }
    Process {
        running: root.awake && root.gpuOk
        onStarted: root.gpuStarted = Date.now()
        onExited: { root.gpuOk = false; gpuBack.interval = Date.now() - root.gpuStarted > 30000 ? 3000 : 60000; gpuBack.restart() }
        command: ["sh", "-c", "command -v nvidia-smi >/dev/null && exec nvidia-smi --query-gpu=power.draw,power.limit --format=csv,noheader,nounits -l 3"]
        stdout: SplitParser {
            onRead: line => {
                const p = line.split(",").map(parseFloat);
                if (isNaN(p[0])) return;
                root.gpuWatts = p[0];
                if (p[1] > 0) root.gpuWattsMax = p[1];
            }
        }
    }

    // ---------- niri: window and workspace changes ----------
    // A window "changed" is usually only its title: skip those.
    property var niriWinKeys: ({})
    property bool evOk: true
    property real evStarted: 0
    Timer { id: evBack; onTriggered: root.evOk = true }
    Process {
        running: root.niri && root.evOk
        onStarted: root.evStarted = Date.now()
        onExited: { root.evOk = false; evBack.interval = Date.now() - root.evStarted > 30000 ? 2000 : 60000; evBack.restart(); pet.recheck() }
        command: ["niri", "msg", "-j", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith('{"WindowOpenedOrChanged"')) {
                    try {
                        const w = JSON.parse(line).WindowOpenedOrChanged.window;
                        const k = w.workspace_id + "|" + w.is_floating;
                        if (root.niriWinKeys[w.id] === k) return;
                        root.niriWinKeys[w.id] = k;
                    } catch (e) {}
                }
                if (/^\{"(Window(sChanged|OpenedOrChanged|Closed|LayoutsChanged)|Workspace(sChanged|Activated))/.test(line))
                    pet.recheck();
            }
        }
    }

    Pet { id: pet; shell: root }
}
