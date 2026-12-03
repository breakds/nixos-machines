# Home Assistant

Solar and EV charging notes from 2026-11-01. Configuration lives in
[default.nix](default.nix); the running instance is <https://hast.breakds.org>.

## HTTP settings on a fresh install

Home Assistant stores its HTTP settings under Settings → System → Network.
On a fresh install, connect on the default port 8123 from Octavian, then
set the listen address to `0.0.0.0` and the port to `7123`, as required
by the service registry, nginx and the firewall. Enable forwarded headers
and trust the three individual addresses `0.0.0.0/32`, `127.0.0.1/32` and
`::1/128`. Restart Home Assistant and check <https://hast.breakds.org>.

## Hardware

- EG4 FlexBOSS21 hybrid inverter, connected to an EG4 GridBOSS gateway.
- GridBOSS supplies the house and SP1, which supplies the garage, including the
  Wallbox Pulsar Plus charger. Total load includes both branches, confirmed by
  Break.
- Two EG4 WallMount All Weather batteries, each 51.2 V, 280 Ah / 14.3 kWh.
  Combined capacity is 560 Ah, about 28.6 kWh nominal. One percentage point of
  charge is about 0.29 kWh; usable energy depends on reserve and losses.
- Vehicle: US-market 2025 Volkswagen ID. Buzz. No vehicle integration is installed.

```mermaid
flowchart LR
    Solar[Solar panels] --> Inverter[FlexBOSS21]
    Battery[Battery bank] <--> Inverter
    Inverter <--> Boss[GridBOSS]
    Grid[Utility grid] <--> Boss
    Boss --> House[House]
    Boss --> Garage[SP1 garage and Wallbox]
```

The FlexBOSS21 connects to GridBOSS through its terminal named GRID. That terminal
carries power in both directions; its power reading is not necessarily utility
import/export. SP1 can be supplied by solar, battery, or grid power.

References: [GridBOSS manual](https://eg4electronics.com/wp-content/uploads/2024/07/EG4-Grid-BOSS-User-Manual.pdf),
[battery specifications](https://eg4electronics.com/categories/batteries/eg4-wallmount-all-weather-battery/).

## Power readings

SolarAssistant at `10.77.1.52` publishes to Home Assistant over MQTT. The device
appears as `Luxpower LXP`, with entities named `eg4_*`.

| Entity | Meaning |
| --- | --- |
| `sensor.eg4_pv_power` | Total solar production, W. |
| `sensor.eg4_load_power` | Combined house and garage demand, including Wallbox, W. |
| `sensor.eg4_battery_state_of_charge` | Combined home-battery charge level, %. |
| `sensor.eg4_battery_power` | Positive when charging, negative when discharging, W. |
| `sensor.eg4_grid_power` | Reported net utility power; positive import, negative export, W. Only the zero-flow case has been checked against actual conditions. |
| `sensor.eg4_grid_power_ld` | Working interpretation: power through the FlexBOSS GRID terminal toward/from GridBOSS. Negative while supplying GridBOSS. Exact register mapping remains unverified. |

In one observed snapshot, solar was 3,522 W, total load 1,106 W, battery charging
2,254 W, grid power 0 W, and Grid power LD -1,106 W. Break confirmed utility input
was zero and whole-house load about 1,100 W. The roughly 160 W balance difference
can include conversion losses and measurement timing.

Do not add Grid power LD to load power: that would count the observed flow twice.
The generic essential/non-essential load labels should not be equated with the
house/SP1 branches. A zero essential-load reading does not mean the house is idle.
No separate SP1 power entity was found in Home Assistant.

See [SolarAssistant's power sign conventions](https://origin.solar-assistant.io/help/integration/rest-api#topic-structure).

## Wallbox

The built-in integration uses myWallbox cloud access through an invited
email/password account with Admin rights in the charger's organization. The owner
uses Apple sign-in. Cloud data normally refreshes every 90 seconds.

| Entity | Purpose |
| --- | --- |
| `sensor.wallbox_pulsar_plus_sn_1347792_status_description` | Charger status. |
| `sensor.wallbox_pulsar_plus_sn_1347792_charging_power` | Charging power, kW; EG4 power sensors use W. |
| `number.wallbox_pulsar_plus_sn_1347792_maximum_charging_current` | Current limit, A. Observed setting: 24 A; exposed range: 6–40 A. Preserve the existing cap until deliberately changed. |
| `switch.wallbox_pulsar_plus_sn_1347792_pause_resume` | On resumes charging; off pauses it. Unavailable in Ready state is expected. |

The UI-managed [Vehicle dashboard](https://hast.breakds.org/dashboard-vehicle/home)
contains Wallbox readings, controls, and 24-hour power history.

Control the charger through Wallbox; switching SP1 would interrupt other garage
loads too. The solar-charging goal does not require vehicle battery telemetry.
The charging algorithm is deferred, and no solar forecast feed or charging
automation is configured in Home Assistant.

See the [Wallbox integration documentation](https://www.home-assistant.io/integrations/wallbox/).

## Charging test on 2026-11-01

Tested through Home Assistant with the ID. Buzz connected. The starting current
limit was 24 A and charging was enabled. All test limits stayed at or below 24 A.

| Test | Observed result |
| --- | --- |
| Set 6 A | Charging power fell; a second test after resume settled at 1.51 kW. |
| Set 12 A | Charging power increased; Wallbox reported 2.69–2.71 kW. |
| Pause | Wallbox eventually reported Paused, switch off, and 0 kW. |
| Resume after about three minutes | Charging restarted at 6 A without unplugging; status Charging, switch on, 1.51 kW. |
| Restore starting state | Restored 24 A with charging enabled; Wallbox reported Charging and 5.50 kW. |

EG4 total load fell when charging was reduced or paused, and rose when charging
was increased or resumed. The home battery changed between charging and
discharging as demand and solar production changed. This supports the confirmed
interpretation that total load includes the garage charger.

Commands were accepted in about one second, but Wallbox status/power feedback
lagged by about 90 seconds. EG4 readings showed the physical load changes sooner.
Successful command responses alone do not establish the resulting charging state.
No Wallbox errors appeared in the Home Assistant journal during the test.

Logs are on Octavian at
`/var/lib/hass/hardware-tests/wallbox-20261101/events.jsonl`; `initial.json` in the
same directory records the starting current limit and charging-switch state.

### Detecting the car connection

There is no dedicated plug sensor exposed by this integration. The status was
Ready before the car was connected, Charging while drawing power, and Paused
while still physically connected at zero power. These states can support a
derived connection indicator; zero charging power alone cannot.

Unavailable or offline data must not mean unplugged. The unplug/replug transition,
charge-target state, and other status values still need verification before
using such an indicator in automation.

## Checks before automation

- Compare HA grid power with GridBOSS monitoring during nonzero utility import or
  export to confirm meter coverage and direction.
- Compare battery charge level with the battery/EG4 display and confirm the power
  sign during both charging and discharging.
- Test resume after a longer idle period; the completed test paused for about
  three minutes.
- Check charger status after unplug/replug and when the car reaches its charge
  target.
