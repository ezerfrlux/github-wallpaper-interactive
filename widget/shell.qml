import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// A transparent layer-shell surface in the Bottom layer:
//   * above Omarchy's wallpaper (Background layer)
//   * below every normal window (tiling keeps working)
//   * no keyboard focus, no taskbar entry, no window-switcher entry
ShellRoot {
  id: shellRoot

  property var contributions: ({})
  property var settings: ({})
  property string lastUpdated: ""

  function parseObject(text) {
    try {
      var value = JSON.parse(text);
      return value && typeof value === "object" ? value : null;
    } catch (error) {
      return null;
    }
  }

  function readData() {
    var parsed = parseObject(dataFile.text());
    if (!parsed || !parsed.weeks)
      return;
    if (parsed.updated_at === lastUpdated)
      return;
    lastUpdated = parsed.updated_at || "";
    contributions = parsed;
    console.log("[github-wallpaper] calendar updated:", lastUpdated,
                "total", parsed.total, "weeks", parsed.weeks.length);
  }

  function readSettings() {
    var parsed = parseObject(settingsFile.text());
    settings = parsed || ({});
  }

  FileView {
    id: dataFile
    path: Quickshell.env("HOME") + "/.cache/github-wallpaper/contributions.json"
    watchChanges: true
    printErrors: false
    onLoaded: shellRoot.readData()
    onFileChanged: reload()
  }

  FileView {
    id: settingsFile
    path: Quickshell.env("HOME") + "/.config/github-wallpaper/widget.json"
    watchChanges: true
    printErrors: false
    onLoaded: shellRoot.readSettings()
    onFileChanged: reload()
  }

  // Belt and braces: some editors replace files via rename, which can drop
  // inotify watches. A cheap poll keeps the widget in sync without flicker.
  Timer {
    interval: 5000
    running: true
    repeat: true
    onTriggered: {
      dataFile.reload();
      settingsFile.reload();
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      screen: modelData
      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      color: "transparent"
      exclusionMode: ExclusionMode.Ignore

      WlrLayershell.namespace: "github-wallpaper"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      Item {
        id: content
        anchors.fill: parent

        WidgetContent {
          id: widget
          anchors.fill: parent
          calendar: shellRoot.contributions
          settings: shellRoot.settings
        }
      }

      // Only the grid and repo cards accept pointer input. Everywhere else
      // the desktop behaves as if the widget were not there at all.
      mask: Region {
        Region {
          x: Math.round(widget.gridX || 0)
          y: Math.round(widget.gridY || 0)
          width: Math.round(widget.gridW || 0)
          height: Math.round(widget.gridH || 0)
        }
        Region {
          x: Math.round(widget.reposX || 0)
          y: Math.round(widget.reposY || 0)
          width: Math.round(widget.reposW || 0)
          height: Math.round(widget.reposH || 0)
        }
      }
    }
  }
}
