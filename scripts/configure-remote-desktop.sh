#!/usr/bin/env bash
set -euo pipefail

if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
  printf 'Run this script as root.\n' >&2
  exit 1
fi

target_user=${TARGET_USER:-}
display=${DISPLAY_NUMBER:-:0}
output=${HEADLESS_OUTPUT:-Virtual-1}
resolution=${HEADLESS_RESOLUTION:-1920x1080}
vnc_port=${VNC_PORT:-5900}

if [[ -z "$target_user" ]]; then
  printf 'TARGET_USER is required.\n' >&2
  exit 1
fi
if [[ -z "${VNC_PASSWORD:-}" ]]; then
  printf 'VNC_PASSWORD is required.\n' >&2
  exit 1
fi

target_home=$(getent passwd "$target_user" | cut -d: -f6)
target_uid=$(id -u "$target_user")
target_gid=$(id -g "$target_user")
if [[ -z "$target_home" || ! -d "$target_home" ]]; then
  printf 'Home directory not found for %s\n' "$target_user" >&2
  exit 1
fi
if ! command -v x0vncserver >/dev/null 2>&1; then
  printf 'x0vncserver is required. Install tigervnc-scraping-server first.\n' >&2
  exit 1
fi
if ! command -v vncpasswd >/dev/null 2>&1; then
  printf 'vncpasswd is required. Install tigervnc-common first.\n' >&2
  exit 1
fi

vnc_executable=$(readlink -f "$(command -v x0vncserver)")
kysec_after=
kysec_label_exec_start_pre=
kysec_netctl_exec_start_pre=
if command -v kysec_set >/dev/null 2>&1; then
  kysec_set -n exectl -v verified "$vnc_executable"
  kysec_after='kysec-daemon.service kysec-auth-daemon.service kysec-sync-daemon.service'
  kysec_label_exec_start_pre="ExecStartPre=+$(command -v kysec_set) -n exectl -v verified $vnc_executable"
fi
if command -v kysec_netctl >/dev/null 2>&1; then
  kysec_netctl --set -a "$vnc_executable" -s allow -n x0vncserver -t 1
  kysec_after='kysec-daemon.service kysec-auth-daemon.service kysec-sync-daemon.service'
  kysec_netctl_exec_start_pre="ExecStartPre=+$(command -v kysec_netctl) --set -a $vnc_executable -s allow -n x0vncserver -t 1"
fi

install -d -m 700 -o "$target_uid" -g "$target_gid" "$target_home/.vnc"
password_tmp=$(mktemp)
trap 'rm -f "$password_tmp"' EXIT
printf '%s\n' "$VNC_PASSWORD" | runuser -u "$target_user" -- vncpasswd -f > "$password_tmp"
install -m 600 -o "$target_uid" -g "$target_gid" "$password_tmp" "$target_home/.vnc/passwd"
unset VNC_PASSWORD

install -d -m 755 /etc/systemd/logind.conf.d
cat > /etc/systemd/logind.conf.d/99-kylin-remote-build.conf <<'EOF'
[Login]
HandlePowerKey=ignore
HandleSuspendKey=ignore
HandleHibernateKey=ignore
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
IdleAction=ignore
IdleActionSec=0
EOF

systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
systemctl kill -s HUP systemd-logind.service || true

cat > /usr/local/sbin/kylin-headless-display <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

target_user=$1
display=$2
output=$3
resolution=$4
target_home=$(getent passwd "$target_user" | cut -d: -f6)
xauthority="$target_home/.Xauthority"

run_x() {
  runuser -u "$target_user" -- env DISPLAY="$display" XAUTHORITY="$xauthority" "$@"
}

for _ in $(seq 1 120); do
  if [[ -S "/tmp/.X11-unix/X${display#:}" && -r "$xauthority" ]] && run_x xrandr --query >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

run_x xrandr --query >/dev/null
if ! run_x xrandr --query | grep -q "^${output} connected"; then
  printf 'Configured output is not connected: %s\n' "$output" >&2
  exit 1
fi
if ! run_x xrandr --query | grep -A40 "^${output} connected" | grep -Eq "^[[:space:]]+${resolution}[[:space:]]"; then
  printf 'Configured mode is not available on %s: %s\n' "$output" "$resolution" >&2
  exit 1
fi

run_x xset s off
run_x xset s noblank
run_x xset -dpms
run_x xrandr --output "$output" --mode "$resolution" --primary
EOF
chmod 755 /usr/local/sbin/kylin-headless-display

cat > /usr/local/bin/kylin-remote-session-settings <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

sleep "${REMOTE_SETTINGS_DELAY:-5}"
xset s off >/dev/null 2>&1 || true
xset s noblank >/dev/null 2>&1 || true
xset -dpms >/dev/null 2>&1 || true

has_schema() {
  gsettings list-schemas | grep -qx "$1"
}

set_if_writable() {
  local schema=$1
  local key=$2
  local value=$3
  if gsettings writable "$schema" "$key" | grep -qx true; then
    gsettings set "$schema" "$key" "$value"
  fi
}

if has_schema org.ukui.power-manager; then
  set_if_writable org.ukui.power-manager sleep-display-ac 0
  set_if_writable org.ukui.power-manager sleep-display-battery 0
  set_if_writable org.ukui.power-manager sleep-display-ups 0
  set_if_writable org.ukui.power-manager sleep-computer-ac 0
  set_if_writable org.ukui.power-manager sleep-computer-battery 0
  set_if_writable org.ukui.power-manager sleep-computer-ups 0
  set_if_writable org.ukui.power-manager idle-dim-ac false
  set_if_writable org.ukui.power-manager idle-dim-battery false
  set_if_writable org.ukui.power-manager button-lid-ac nothing
  set_if_writable org.ukui.power-manager button-lid-battery nothing
  set_if_writable org.ukui.power-manager button-suspend nothing
  set_if_writable org.ukui.power-manager button-hibernate nothing
  set_if_writable org.ukui.power-manager lock-use-screensaver false
  set_if_writable org.ukui.power-manager lock-blank-screen false
fi

if has_schema org.ukui.screensaver; then
  set_if_writable org.ukui.screensaver idle-activation-enabled false
  set_if_writable org.ukui.screensaver sleep-activation-enabled false
  set_if_writable org.ukui.screensaver lock-enabled false
  set_if_writable org.ukui.screensaver idle-lock-enabled false
fi

if has_schema org.gnome.desktop.session; then
  set_if_writable org.gnome.desktop.session idle-delay 'uint32 0'
fi
if has_schema org.gnome.desktop.screensaver; then
  set_if_writable org.gnome.desktop.screensaver idle-activation-enabled false
  set_if_writable org.gnome.desktop.screensaver lock-enabled false
  set_if_writable org.gnome.desktop.screensaver ubuntu-lock-on-suspend false
fi
EOF
chmod 755 /usr/local/bin/kylin-remote-session-settings

install -d -m 755 -o "$target_uid" -g "$target_gid" "$target_home/.config/autostart"
cat > "$target_home/.config/autostart/kylin-remote-session-settings.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Remote desktop session settings
Exec=/usr/local/bin/kylin-remote-session-settings
NoDisplay=true
OnlyShowIn=UKUI;
X-GNOME-Autostart-enabled=true
EOF
chown "$target_uid:$target_gid" "$target_home/.config/autostart/kylin-remote-session-settings.desktop"
chmod 644 "$target_home/.config/autostart/kylin-remote-session-settings.desktop"

cat > /etc/systemd/system/kylin-headless-display.service <<EOF
[Unit]
Description=Keep the Kylin X11 virtual display active
After=display-manager.service
Wants=display-manager.service

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/kylin-headless-display $target_user $display $output $resolution
RemainAfterExit=yes
TimeoutStartSec=150

[Install]
WantedBy=graphical.target
EOF

cat > /etc/systemd/system/x0vncserver.service <<EOF
[Unit]
Description=TigerVNC server for the existing Kylin X11 desktop
After=kylin-headless-display.service network-online.target $kysec_after
Requires=kylin-headless-display.service
Wants=network-online.target

[Service]
Type=simple
User=$target_user
Group=$(id -gn "$target_user")
Environment=HOME=$target_home
$kysec_label_exec_start_pre
$kysec_netctl_exec_start_pre
ExecStart=$vnc_executable -display $display -rfbport $vnc_port -PasswordFile=$target_home/.vnc/passwd -SecurityTypes=TLSVnc,VncAuth -AlwaysShared=1 -AcceptSetDesktopSize=0 -FrameRate=30
Restart=always
RestartSec=3

[Install]
WantedBy=graphical.target
EOF

desktop_env=(
  env
  DISPLAY="$display"
  XAUTHORITY="$target_home/.Xauthority"
  DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$target_uid/bus"
)
gsettings_for_user() {
  runuser -u "$target_user" -- "${desktop_env[@]}" gsettings "$@"
}

if gsettings_for_user list-schemas | grep -qx org.ukui.power-manager; then
  gsettings_for_user set org.ukui.power-manager sleep-display-ac 0
  gsettings_for_user set org.ukui.power-manager sleep-display-battery 0
  gsettings_for_user set org.ukui.power-manager sleep-display-ups 0
  gsettings_for_user set org.ukui.power-manager sleep-computer-ac 0
  gsettings_for_user set org.ukui.power-manager sleep-computer-battery 0
  gsettings_for_user set org.ukui.power-manager sleep-computer-ups 0
  gsettings_for_user set org.ukui.power-manager idle-dim-ac false
  gsettings_for_user set org.ukui.power-manager idle-dim-battery false
  gsettings_for_user set org.ukui.power-manager button-lid-ac 'nothing'
  gsettings_for_user set org.ukui.power-manager button-lid-battery 'nothing'
  gsettings_for_user set org.ukui.power-manager button-suspend 'nothing'
  gsettings_for_user set org.ukui.power-manager button-hibernate 'nothing'
  gsettings_for_user set org.ukui.power-manager lock-use-screensaver false
  gsettings_for_user set org.ukui.power-manager lock-blank-screen false
fi

if gsettings_for_user list-schemas | grep -qx org.ukui.screensaver; then
  gsettings_for_user set org.ukui.screensaver idle-activation-enabled false
  gsettings_for_user set org.ukui.screensaver sleep-activation-enabled false
  gsettings_for_user set org.ukui.screensaver lock-enabled false
  gsettings_for_user set org.ukui.screensaver idle-lock-enabled false
fi

if gsettings_for_user list-schemas | grep -qx org.gnome.desktop.session; then
  gsettings_for_user set org.gnome.desktop.session idle-delay 'uint32 0'
fi
if gsettings_for_user list-schemas | grep -qx org.gnome.desktop.screensaver; then
  gsettings_for_user set org.gnome.desktop.screensaver idle-activation-enabled false
  gsettings_for_user set org.gnome.desktop.screensaver lock-enabled false
  gsettings_for_user set org.gnome.desktop.screensaver ubuntu-lock-on-suspend false
fi

systemctl daemon-reload
systemctl enable --now kylin-headless-display.service
systemctl enable --now x0vncserver.service

systemctl is-enabled kylin-headless-display.service
systemctl is-active kylin-headless-display.service
systemctl is-enabled x0vncserver.service
systemctl is-active x0vncserver.service
ss -ltn | awk -v port=":$vnc_port" '$4 ~ port "$" { print; found = 1 } END { exit !found }'
runuser -u "$target_user" -- env DISPLAY="$display" XAUTHORITY="$target_home/.Xauthority" xrandr --query
