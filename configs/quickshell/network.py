import json
import sys
import time

from gi.repository import Gio, GLib

NM = "org.freedesktop.NetworkManager"
ROOT = "/org/freedesktop/NetworkManager"
DEVICE = NM + ".Device"
WIRELESS = DEVICE + ".Wireless"
AP = NM + ".AccessPoint"
PROFILE = NM + ".Settings.Connection"
ACTIVE = NM + ".Connection.Active"
PROPS = "org.freedesktop.DBus.Properties"

bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)


def call(path, interface, method, signature=None, args=()):
    params = GLib.Variant(signature, args) if signature else None

    result = bus.call_sync(
        NM,
        path,
        interface,
        method,
        params,
        None,
        Gio.DBusCallFlags.ALLOW_INTERACTIVE_AUTHORIZATION,
        15000,
        None,
    )

    return result.unpack()


def properties(path, interface):
    return call(path, PROPS, "GetAll", "(s)", (interface,))[0]


def wifi_device():
    devices = []

    for path in call(ROOT, NM, "GetDevices")[0]:
        info = properties(path, DEVICE)

        if info.get("DeviceType") == 2 and info.get("Managed"):
            devices.append((info.get("State") == 100, path))

    devices.sort(reverse=True)

    return devices[0][1] if devices else None


def security_type(info):
    flags = info.get("WpaFlags", 0) | info.get("RsnFlags", 0)

    if flags & 0x100:
        return "WPA-Personal", "wpa-psk"

    if flags & 0x400:
        return "WPA3-Personal", "sae"

    if flags & (0x200 | 0x2000):
        return "Enterprise", "wpa-eap"

    if flags & (0x800 | 0x1000):
        return "Enhanced Open", "owe"

    if info.get("Flags", 0) & 1:
        return "Secured", "unsupported"

    return "Open", ""


def saved_profiles(device):
    profiles = []

    for path in properties(device, DEVICE).get("AvailableConnections", []):
        try:
            settings = call(path, PROFILE, "GetSettings")[0]
            wireless = settings.get("802-11-wireless", {})

            if "ssid" not in wireless:
                continue

            security = settings.get("802-11-wireless-security", {})

            profiles.append({
                "path": path,
                "ssid": bytes(wireless["ssid"]),
                "key_mgmt": security.get("key-mgmt", ""),
            })

        except GLib.Error:
            continue

    return profiles


def find_profile(profiles, ssid, key_mgmt):
    for profile in profiles:
        if profile["ssid"] != ssid:
            continue

        saved_key = profile["key_mgmt"]

        if saved_key == key_mgmt:
            return profile["path"]

        if key_mgmt == "sae" and saved_key == "wpa-psk":
            return profile["path"]

    return ""


def access_points(device):
    wireless = properties(device, WIRELESS)
    active = wireless.get("ActiveAccessPoint", "/")
    connected = properties(device, DEVICE).get("State") == 100
    profiles = saved_profiles(device)
    networks = {}

    for path in call(device, WIRELESS, "GetAccessPoints")[0]:
        try:
            info = properties(path, AP)
        except GLib.Error:
            continue

        ssid = bytes(info.get("Ssid", []))

        if not ssid or info.get("Mode", 2) != 2:
            continue

        label, key_mgmt = security_type(info)
        profile = find_profile(profiles, ssid, key_mgmt)

        entry = {
            "path": path,
            "name": ssid.decode("utf-8", errors="replace"),
            "signal": info.get("Strength", 0),
            "security": label,
            "keyMgmt": key_mgmt,
            "connected": connected and path == active,
            "saved": bool(profile),
            "profile": profile,
        }

        key = (ssid, key_mgmt)
        old = networks.get(key)

        if old is None or (
            entry["connected"], entry["signal"]
        ) > (
            old["connected"], old["signal"]
        ):
            networks[key] = entry

    return sorted(
        networks.values(),
        key=lambda n: (
            not n["connected"],
            not n["saved"],
            -n["signal"],
            n["name"].lower(),
        ),
    )


def snapshot():
    info = properties(ROOT, NM)
    enabled = info.get("WirelessEnabled", False)
    hardware = info.get("WirelessHardwareEnabled", False)
    device = wifi_device()

    return {
        "enabled": enabled,
        "hardware": hardware,
        "available": bool(device),
        "networks": access_points(device) if enabled and device else [],
    }


def wait_connected(active):
    deadline = time.monotonic() + 40

    while time.monotonic() < deadline:
        try:
            state = properties(active, ACTIVE).get("State", 0)
        except GLib.Error:
            raise RuntimeError("Connection ended before activation.")

        if state == 2:
            return

        if state == 4:
            raise RuntimeError("Connection failed.")

        time.sleep(0.5)

    raise RuntimeError("Connection timed out.")


def connect_network(device, request):
    path = request["path"]

    if path not in call(device, WIRELESS, "GetAccessPoints")[0]:
        raise RuntimeError("Network is no longer available. Scan again.")

    info = properties(path, AP)
    ssid = bytes(info["Ssid"])
    _, key_mgmt = security_type(info)

    profile = find_profile(saved_profiles(device), ssid, key_mgmt)

    if profile:
        active = call(
            ROOT, NM, "ActivateConnection",
            "(ooo)", (profile, device, path)
        )[0]

        wait_connected(active)
        return "Connected successfully."

    settings = {}

    if key_mgmt in ("wpa-psk", "sae"):
        password = request.get("password", "")

        if not password:
            raise RuntimeError("A Wi-Fi password is required.")

        settings["802-11-wireless-security"] = {
            "key-mgmt": GLib.Variant("s", key_mgmt),
            "psk": GLib.Variant("s", password),
        }

    elif key_mgmt == "owe":
        settings["802-11-wireless-security"] = {
            "key-mgmt": GLib.Variant("s", "owe"),
        }

    elif key_mgmt:
        raise RuntimeError("Use advanced settings for this network.")

    profile, active, _ = call(
        ROOT,
        NM,
        "AddAndActivateConnection2",
        "(a{sa{sv}}ooa{sv})",
        (
            settings,
            device,
            path,
            {"persist": GLib.Variant("s", "memory")},
        ),
    )

    try:
        wait_connected(active)

    except Exception:
        # Remove only the temporary profile created by this attempt.
        # Existing saved profiles are never deleted.
        try:
            call(profile, PROFILE, "Delete")
        except GLib.Error:
            pass
        raise

    try:
        call(profile, PROFILE, "Save")
    except GLib.Error:
        return "Connected, but NetworkManager could not save the profile."

    return "Connected successfully."


def action(request):
    operation = request["operation"]

    if operation == "radio":
        call(
            ROOT,
            PROPS,
            "Set",
            "(ssv)",
            (
                NM,
                "WirelessEnabled",
                GLib.Variant("b", bool(request["enabled"])),
            ),
        )
        return "Wi-Fi enabled." if request["enabled"] else "Wi-Fi disabled."

    device = wifi_device()

    if not device:
        raise RuntimeError("No managed Wi-Fi adapter found.")

    if operation == "scan":
        call(device, WIRELESS, "RequestScan", "(a{sv})", ({},))
        return "Scan requested. Results will update automatically."

    if operation == "disconnect":
        call(device, DEVICE, "Disconnect")
        return "Disconnected."

    if operation == "connect":
        return connect_network(device, request)

    raise RuntimeError("Unknown operation.")


def main():
    mode = sys.argv[1]

    try:
        if mode == "list":
            result = snapshot()
        elif mode == "action":
            request = json.loads(sys.stdin.readline())
            result = {"ok": True, "message": action(request)}
        else:
            raise RuntimeError("Unknown command.")

    except RuntimeError as error:
        result = {"ok": False, "message": str(error)}

    except Exception:
        result = {
            "ok": False,
            "message": "NetworkManager operation failed. Check the connection or use advanced settings.",
        }

    print(json.dumps(result))


if __name__ == "__main__":
    main()
