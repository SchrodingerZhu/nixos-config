# Capture for the sudden stops of this machine. Three of its last five boots
# (8, 9 and 17 December 2026) ended with no shutdown sequence and no message
# before the stop. journald writes to disk every 5 minutes by default, so the
# last minutes before a stop were not in the journal.
{ pkgs, ... }:
{
  services.journald.extraConfig = ''
    SyncIntervalSec=5s
  '';

  # One line a minute with the state that tells a thermal or memory problem
  # from a stop without a cause: read the last lines of the boot before with
  # `journalctl -b -1 -t health-log -n 20`.
  systemd.services.health-log = {
    description = "Log temperature, load, memory and battery";
    path = [ pkgs.gawk ];
    serviceConfig = {
      Type = "oneshot";
      SyslogIdentifier = "health-log";
    };
    script = ''
      hot=0
      zone=none
      for z in /sys/class/thermal/thermal_zone*; do
        t=$(cat "$z/temp" 2>/dev/null) || continue
        if [ "$t" -gt "$hot" ]; then
          hot=$t
          zone=$(cat "$z/type")
        fi
      done
      read -r load _ < /proc/loadavg
      available=$(awk '/MemAvailable/ { print int($2 / 1024) }' /proc/meminfo)
      battery=/sys/class/power_supply/BAT1
      echo "hottest=$((hot / 1000))C ($zone) load=$load mem_available=''${available}MiB" \
        "battery=$(cat $battery/capacity)% $(cat $battery/status)" \
        "ac=$(cat /sys/class/power_supply/ADP1/online)"
    '';
  };
  systemd.timers.health-log = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "minutely";
      AccuracySec = "1s";
    };
  };
}
