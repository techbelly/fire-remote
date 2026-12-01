# FireRemote

A Fire TV remote in the Mac menubar. It is not Amazon's and has nothing to do
with them.

<img src="screenshot.png" width="266" alt="The remote's window: guide, apps and power; the direction pad; back, home and menu; rewind, play and fast forward; volume and mute; a button for typing text; and a line saying it is connected.">

## Building

It needs macOS 14 or later and Apple's command line tools
(`xcode-select --install`). Xcode itself is not needed.

    ./build.sh
    open build/FireRemote.app

A remote appears in the menubar. Click it for the window.

## Setting up

The laptop and the stick must be on the same network. Nothing needs turning
on on the stick.

1. macOS asks whether FireRemote may find devices on your local network.
   Allow it. (If you missed it: System Settings, Privacy & Security, Local
   Network.)
2. Find the stick's address on the TV: Settings, My Fire TV, About, Network.
3. In the window, click the gear, type the address and press return. Until
   you do, it tries the author's, 192.168.1.162.
4. Click "Pair with the stick". The TV shows a PIN; type it in. This is how
   Amazon's phone app pairs, and it is needed only once.

The line at the bottom says how things stand; clicking it tries again.

The app starts at login from the first time it is run, and the switch for
that is behind the gear too. It is started from wherever it was built, so
settle where the folder lives first.

Built for a Fire TV Stick 4K Plus on Fire OS 8, and tried on nothing else.
Power, the apps list and typing text have had less use than the rest.

## Keys

With the window open the keyboard is the remote. Holding a key holds the
button, so long presses and scrolling work as they do on the real one.

| Key              | Button          |
| ---------------- | --------------- |
| arrows           | up, down, left, right |
| return           | select          |
| delete, esc      | back            |
| space            | play or pause   |
| H, M, G          | home, menu, TV guide |
| [ and ]          | rewind, fast forward |
| - and =, 0       | volume down and up, mute |
| /                | type text; return sends it, esc gives up |

Power has no key, so that it cannot be hit by accident. The grid button
lists the stick's apps and starts the one you pick.

## How it works

The stick runs a small web service for Amazon's phone app: JSON over HTTPS on
port 8080, undocumented. A button is a POST naming it, with `keyDown` or
`keyUp` in the body. Volume, mute and power are different in kind: the stick
passes them to the TV over HDMI-CEC, which is why they work here though the
stick itself ignores volume keys. (The real remote does volume by infrared,
straight to the TV.)

The service stops listening when it has not been used for a while. A POST to
`http://stick:8009/apps/FireTVRemote` starts it again, and the app does that
whenever a call finds nobody home.

- `Key.swift`: the buttons, and which laptop keys mean them
- `Wire.swift`: what is said to the stick, and what it says back
- `Stick.swift`: sending a call, waking the service when it is asleep
- `Remote.swift`: what keyboard and mouse do; pairing; starting at login
- `RemoteView.swift`: the window

## What was tried first

`adb shell input keyevent` works but takes a second a press. `adb shell hid -`
makes the laptop a virtual HID remote and is instant, but the stick ignores
volume keys from any remote, and it needs developer mode and an adb server.
Neither was ever committed; this note is what is left of them.
