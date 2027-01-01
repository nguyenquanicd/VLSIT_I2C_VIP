# Bounded I2C bus clear

Use `clear_bus_bounded(budget, released, pulses, status)` or set a positive `p_budget` on `i2c_clear_bus_seq`. Run recovery after externally quiescing any other controllers. The ordinary retry and arbitration paths leave recovery as an explicit action.

The controller first releases both lines and waits for SCL high. If SDA is already high, recovery completes without driving a pulse. If SDA is held low, the controller supplies up to nine open-drain SCL pulses with SDA released. Each pulse waits for the resolved SCL to rise and honors the current `phase_ticks`. As soon as SDA is observed high, the controller generates a STOP. The reported pulse count excludes the SCL transition used to form STOP. Both output drivers release on every operational exit, including reset and timeout.

The budget counts reference-clock rising edges from entry. Set the outer UVM watchdog above that budget. Use `p_pulses` to observe completed recovery clocks and `p_released` to confirm success. Check the UVM completion first if the sequence ends during reset or hits the outer watchdog. Leaving `p_budget` at zero selects the original `clear_bus` path.

| Status | Meaning |
| --- | --- |
| 0 | Bus free |
| 1 | Invalid budget or phase length |
| 2 | SDA remains low after nine pulses or after the STOP release |
| 4 | Budget expired while the operation was still in progress |
| 5 | Unknown line level prevents recovery |
| 6 | Reset interrupted recovery |
| 7 | SCL held low |

If SCL stays low or SDA remains held, use the bus fixture's reset or power-cycle procedure where applicable. The VIP drives only its open-drain outputs.

[NXP UM10204 §3.1.16 Bus clear](https://www.nxp.com/docs/en/user-guide/UM10204.pdf#page=19)
