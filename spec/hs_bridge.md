# I2C mixed-speed bus bridge

Instantiate `i2c_hs_bridge` between two resolved open-drain bus segments, each with its own SCL and SDA pull-ups. Connect the controller and any devices that receive High-speed traffic to the `hs_*` pair. Connect Standard-mode or Fast-mode devices that should be isolated during High-speed traffic to the `fs_*` pair. One bridge controls the boundary. Both switches are closed during F/S traffic, so arbitration, acknowledgements and clock stretching propagate across the boundary at the F/S cadence.

The bridge detects START, the High-speed master code and its released ninth bit from the resolved pins. It also accepts a released START byte followed by Repeated START before that code. An ACK on the master code leaves both segments connected. After a valid code, the bridge opens the SDA switch during SCL LOW and holds F/S SDA low. It opens the SCL switch when both clocks rise, leaving F/S SCL high during the isolated transfer. A later Hs Repeated START keeps the switches open. Hs STOP rejoins the clocks when both are high and releases F/S SDA to produce the F/S STOP. The data switch closes when both buses are high again.

To exercise recovery, drive F/S SCL low continuously for at least `FS_RECOVERY_LOW`, which defaults to `1us`. While isolated, this recloses both switches and releases the SDA hold. Asserting `rst_n` low also restores connected operation. `clock_connected`, `data_connected` and `fs_sda_held` expose the three switch states for harness observation.

~~~systemverilog
  tri1 scl_hs, sda_hs, scl_fs, sda_fs;

  i2c_hs_bridge bridge (
    .rst_n(rst_n),
    .hs_scl(scl_hs), .hs_sda(sda_hs),
    .fs_scl(scl_fs), .fs_sda(sda_fs),
    .clock_connected(), .data_connected(), .fs_sda_held()
  );
~~~

This is a digital harness model using resolved switch primitives. The 1 ps delay orders SDA switch opening before the F/S clamp asserts. Supply analog rise times, voltage translation and current-source pull-ups separately when modeling electrical behavior. Use the [controller's current-source control](hs_combined.md#controller-current-source-control) for rise assistance on `hs_scl`. Runtime qualification remains NOT_RUN.

[NXP UM10204 §§5.3.5–5.3.8](https://assets.nexperia.com/documents/user-manual/UM10204.pdf#page=42)
