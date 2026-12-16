#!/bin/sh
set -eo pipefail

# Местное время, ЧЧММ. Ночь пересекает полночь.
night=2200
morning=0720
bin=/usr/local/bin

if [ "$(cat /tmp/sysinfo/board_name)" != cudy,wr3000s-v1 ]; then
    echo "leds: поддерживается только Cudy WR3000S v1" >&2
    exit 1
fi
command -v flock >/dev/null
exec 8>/var/run/leds-install.lock
flock 8

# На чистой системе таблицы может ещё не быть. Сохраняем и пустые строки в конце.
read_cron() {
    if [ -e /etc/crontabs/root ]; then
        crontab -l || return 1
    fi
    echo .
}
old=$(read_cron)
new=$(printf '%s' "${old%.}" | awk -v night="$night" -v morning="$morning" '
    function job(time, name) {
        print time % 100, int(time / 100), "* * * /usr/local/bin/leds-" name ".sh"
    }
    NF == 6 && $6 == "/usr/local/bin/leds-night.sh" { if (!n++) job(night, "night"); next }
    NF == 6 && $6 == "/usr/local/bin/leds-morning.sh" { if (!m++) job(morning, "morning"); next }
    { print }
    END {
        if (!n) job(night, "night")
        if (!m) job(morning, "morning")
        print "."
    }
')

if ! command -v mdio >/dev/null 2>&1; then
    apk add mdio-tools
    command -v mdio >/dev/null
fi
mkdir -p "$bin" /etc/hotplug.d/ntp

# Заменяем только полностью записанный файл.
put_script() {
    local tmp content
    content=$(cat)
    if [ -x "$1" ] && printf '%s\n' "$content" | cmp -s - "$1"; then
        return 0
    fi
    tmp=$(mktemp "${1%/*}/.leds.XXXXXX")
    printf '%s\n' "$content" > "$tmp"
    sh -n "$tmp"
    chmod 755 "$tmp"
    mv -f "$tmp" "$1"
}

{
    echo '#!/bin/sh'
    echo "night=$night"
    echo "morning=$morning"
    cat <<'EOF'
set -e
# Повторная проверка нужна и после переноса резервной копии на другую плату.
[ "$(cat /tmp/sysinfo/board_name)" = cudy,wr3000s-v1 ] || exit 1

case "${0##*/}" in
    leds-night.sh) mode=off ;;
    leds-morning.sh) mode=on ;;
    leds-boot.sh) mode=boot ;;
    *) mode=${1:-auto} ;;
esac

exec 9>/var/run/leds.lock
flock 9
decided=/var/run/leds-decided
if [ "$mode" = fallback ]; then
    [ ! -f "$decided" ] || exit 0
    mode=auto
fi
if [ "$mode" = boot ] && [ -f "$decided" ]; then
    mode=auto
fi
if [ "$mode" = auto ]; then
    now=$(date +%H%M)
    if [ "$now" -ge "$night" ] || [ "$now" -lt "$morning" ]; then
        mode=off
    else
        mode=on
    fi
fi

# Триггер radio сообщает о смене состояния. При подключении он может
# оставить нулевую яркость после ночи, даже если точка уже работает.
wifi_led() {
    local phy="$1" led="/sys/class/leds/white:$2" state
    echo 0 > "$led/brightness"
    for state in /sys/class/net/"$phy"-ap*/operstate; do
        if [ -r "$state" ] && grep -qx up "$state"; then
            echo 1 > "$led/brightness"
            break
        fi
    done
    if grep -qw "${phy}radio" "$led/trigger"; then
        echo "${phy}radio" > "$led/trigger"
    fi
}

case "$mode" in
    off|boot)
        for led in /sys/class/leds/white:*; do
            echo none > "$led/trigger"
            echo 0 > "$led/brightness"
        done
        mdio mt7530-0 0:0x1f raw 0x21 0x0008
        ;;
    on)
        echo 1 > /sys/class/leds/white:status/brightness
        wifi_led phy0 wlan-2ghz
        wifi_led phy1 wlan-5ghz
        /etc/init.d/led start white:wan-online
        mdio mt7530-0 0:0x1f raw 0x21 0x000b
        ;;
    *) exit 2 ;;
esac

if [ "$mode" = boot ]; then
    # Пока ждём NTP, обработчик может применить расписание сам.
    flock -u 9
    sleep 60
    exec /usr/local/bin/leds-decide.sh fallback
else
    touch "$decided"
fi
EOF
} | put_script "$bin/leds-decide.sh"

# Старые команды остаются доступны из cron и консоли.
for name in night morning boot; do
    link="$bin/leds-$name.sh"
    [ "$(readlink "$link")" = leds-decide.sh ] || ln -sf leds-decide.sh "$link"
done

put_script /etc/hotplug.d/ntp/99-leds-night <<'EOF'
#!/bin/sh
case "$ACTION" in
    stratum|step) /usr/local/bin/leds-decide.sh auto & ;;
esac
EOF

put_script /etc/init.d/leds-boot <<'EOF'
#!/bin/sh /etc/rc.common
START=99
boot() { /usr/local/bin/leds-boot.sh & }
EOF
/etc/init.d/leds-boot enabled || /etc/init.d/leds-boot enable

if [ "$old" != "$new" ]; then
    current=$(read_cron)
    if [ "$current" != "$old" ]; then
        echo "leds: crontab изменился во время установки, повтори запуск" >&2
        exit 1
    fi
    printf '%s' "${new%.}" | crontab -
    current=$(read_cron)
    if [ "$current" != "$new" ]; then
        echo "leds: не удалось подтвердить запись crontab" >&2
        exit 1
    fi
fi
/etc/init.d/cron enabled || /etc/init.d/cron enable
/etc/init.d/cron running || /etc/init.d/cron start
"$bin/leds-decide.sh" auto
echo "Done!"
