pragma Singleton

// Live network state, for display. With `mujo time auto on`, a change of
// network also has the time zone checked. A network that asks for a login
// before it lets anything through (airport, hotel) has its page opened.
import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    id: root

    readonly property var devices: Networking.devices.values
    readonly property var wifiDevice: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wifiNetwork: wifiDevice ? (wifiDevice.networks.values.find(n => n.connected) ?? null) : null
    readonly property bool wired: devices.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property string ssid: wifiNetwork ? wifiNetwork.name : ""
    readonly property int signal: wifiNetwork ? Math.round(wifiNetwork.signalStrength * 100) : 0
    // NetworkManager reached a login page instead of the internet.
    readonly property bool portal: Networking.connectivity === NetworkConnectivity.Portal

    // `mujo net login` opens the page. It also runs when NetworkManager only
    // says "limited": some networks let its check through nowhere, and the
    // command then looks for the page itself. Once per network and state:
    // not again when the state flickers, again when the login has run out.
    readonly property int connectivity: Networking.connectivity
    property string loginAsked: ""
    onConnectivityChanged: {
        if (connectivity === NetworkConnectivity.Portal || connectivity === NetworkConnectivity.Limited)
            loginCheck.restart();
        else if (connectivity === NetworkConnectivity.Full)
            loginAsked = "";
    }

    Timer {
        id: loginCheck
        interval: 2000
        onTriggered: {
            const limited = root.connectivity === NetworkConnectivity.Limited;
            if (!root.portal && !limited)
                return;
            const name = (root.ssid !== "" ? root.ssid : "wired") + (limited ? " limited" : " portal");
            if (root.loginAsked === name)
                return;
            root.loginAsked = name;
            Mujo.run(["net", "login"]);
        }
    }

    // A new network may be in another time zone. The check waits until the
    // connection has settled; the first one comes shortly after start.
    onSsidChanged: zoneCheck.restart()
    onWiredChanged: zoneCheck.restart()

    Timer {
        id: zoneCheck
        interval: 15000
        running: true
        onTriggered: {
            if (Settings.timeAuto && (root.ssid !== "" || root.wired))
                Mujo.run(["time", "sync"]);
        }
    }
}
