# Headless Display and VNC

`scripts/configure-remote-desktop.sh` keeps the existing Kylin X11/UKUI
desktop available when no physical monitor is detected. It does not create a
separate VNC-only desktop.

## Packages

```bash
sudo apt-get install -y \
  tigervnc-scraping-server tigervnc-common x11-xserver-utils
```

## Configure

Run the script from the logged-in desktop user's account:

```bash
sudo env \
  TARGET_USER="$(id -un)" \
  VNC_PASSWORD='set-a-password' \
  HEADLESS_OUTPUT=Virtual-1 \
  HEADLESS_RESOLUTION=1920x1080 \
  VNC_PORT=5900 \
  bash scripts/configure-remote-desktop.sh
```

The script:

- masks system sleep, suspend, hibernate, and hybrid-sleep targets;
- configures logind to ignore idle, lid, and sleep actions;
- disables UKUI/GNOME idle sleep, screen lock, and display dimming;
- disables the X11 screen saver and DPMS;
- restores the selected XRandR output and mode after desktop login;
- runs TigerVNC against the existing X11 display;
- registers the VNC executable with Kylin KYSEC executable and network control;
- installs a UKUI autostart entry to reapply session settings after login.

KYSEC remains enabled. The script grants only the installed
`x0tigervncserver` executable the labels needed to serve VNC traffic.

## Verify After Reboot

```bash
systemctl is-active kylin-headless-display.service
systemctl is-active x0vncserver.service
systemctl is-enabled sleep.target suspend.target hibernate.target hybrid-sleep.target

DISPLAY=:0 XAUTHORITY="$HOME/.Xauthority" xrandr --current
DISPLAY=:0 XAUTHORITY="$HOME/.Xauthority" xset q
```

Expected results:

- both services are `active`;
- all four sleep targets are `masked`;
- the configured output is connected at the requested resolution;
- screen-saver timeout is `0` and DPMS is disabled.

The VNC service listens on all interfaces. Restrict access with the system
firewall or a trusted private network; do not expose port 5900 directly to the
public Internet.
