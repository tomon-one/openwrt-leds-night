# openwrt-leds-night

[Русская версия](#русский)

Schedules when the LEDs on a Cudy WR3000S v1 turn off, including the Ethernet port LEDs. In the morning, it restores the router status, WAN, and Wi-Fi indicators.

## Compatibility

- **Cudy WR3000S v1** (`cudy,wr3000s-v1`). Tested on OpenWrt 25.12.6.
- Installation requires SSH access as `root` and the `flock` utility. If `mdio` is missing, the installer adds `mdio-tools` via `apk`.

## Installation

Download `leds-restore.sh`. Run the following command on your computer from the directory containing the script. Substitute your router’s address.

```sh
ssh root@192.168.1.1 'sh -s' < leds-restore.sh
```

## Schedule

By default, the LEDs are off from **22:00 to 07:20 in the router’s local time**. After boot, the script applies the schedule when the clock synchronizes over NTP. If it hasn’t synchronized after a minute, the script uses the router’s current time.

To change the scheduled switch times, run `crontab -e` as `root` on the router and edit these two entries.

```cron
0 22 * * * /usr/local/bin/leds-night.sh
20 7 * * * /usr/local/bin/leds-morning.sh
```

To apply the new schedule at boot, after clock synchronization, and when running `auto`, change `night` and `morning` at the top of `leds-restore.sh` in HHMM format and run the installer again. It updates both cron entries.

## Commands

Run these commands on the router over SSH.

```sh
/usr/local/bin/leds-decide.sh off   # turn off the LEDs
/usr/local/bin/leds-decide.sh on    # restore daytime LED behavior
/usr/local/bin/leds-decide.sh auto  # apply the schedule now
```

The next cron job, clock synchronization, or `auto` command reapplies the schedule.

## License

[GNU General Public License v2.0 only (GPL-2.0-only)](LICENSE).

<sub>Built long before daylight</sub>

---

## Русский

Скрипт отключает светодиодные индикаторы Cudy WR3000S v1 по расписанию, в том числе индикаторы портов Ethernet. Утром он восстанавливает индикацию состояния роутера, WAN и Wi‑Fi.

### Совместимость

- **Cudy WR3000S v1** (`cudy,wr3000s-v1`). Проверено на OpenWrt 25.12.6.
- Для установки нужны доступ по SSH от имени `root` и утилита `flock`. Если утилита `mdio` отсутствует, установщик добавит пакет `mdio-tools` через `apk`.

### Установка

Скачайте `leds-restore.sh`. Выполните команду на ПК из каталога со скриптом, указав адрес своего роутера.

```sh
ssh root@192.168.1.1 'sh -s' < leds-restore.sh
```

### Расписание

По умолчанию индикаторы отключены **с 22:00 до 07:20 по местному времени роутера**. После загрузки скрипт выбирает режим при синхронизации часов по NTP. Если синхронизация за минуту не прошла, он использует текущее время роутера.

Чтобы изменить время плановых переключений, откройте `crontab -e` от имени `root` на роутере и отредактируйте две строки.

```cron
0 22 * * * /usr/local/bin/leds-night.sh
20 7 * * * /usr/local/bin/leds-morning.sh
```

Чтобы новое расписание применялось также при загрузке роутера, синхронизации часов и вызове `auto`, измените `night` и `morning` в начале `leds-restore.sh` в формате ЧЧММ и повторите установку. Установщик обновит обе строки в cron.

### Команды

Выполняйте команды на роутере по SSH.

```sh
/usr/local/bin/leds-decide.sh off   # отключить индикаторы
/usr/local/bin/leds-decide.sh on    # восстановить индикацию
/usr/local/bin/leds-decide.sh auto  # применить расписание сейчас
```

Следующее задание cron, синхронизация часов или команда `auto` снова применят расписание.

### Лицензия

[GNU General Public License версии 2.0 (GPL-2.0-only)](LICENSE).

<sub>Собрано задолго до рассвета</sub>
