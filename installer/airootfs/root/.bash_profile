# Start the Lyd installer automatically on the first live TTY login.
if [[ -z "${LYD_INSTALLER_STARTED:-}" && "$(tty 2>/dev/null)" == "/dev/tty1" ]]; then
  export LYD_INSTALLER_STARTED=1
  exec /root/lyd-install
fi
