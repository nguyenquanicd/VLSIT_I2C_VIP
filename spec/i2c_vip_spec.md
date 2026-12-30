# I2C legacy single-request contract

7-bit controller, one byte read or write, open drain with stretch wait. Single-request API excludes Repeated START, 10-bit addressing and multiple controllers.

Drive pins (name and optional width) — scl_low sda_low. Sense pins — scl sda.
Request fields — addr:7 data:8 read_en. Default example — `addr=32; data=165;`.

Supply clk and active-low rst_n. The active driver begins on falling edges. One tick is one clk period. Configure serial timing through clk and the fields above. Use one clock period per CAN or USB bit and two per SPI or I2S bit. Connect split output enables to external pad logic. A low-drive request on an open-drain bus pulls the line low, otherwise release it. Bind passive observations to the corresponding interface pins externally.

The sequence retains the request object. Inspect its aborted flag and 32-bit result after completion. The result holds read samples for implemented read paths. Unsupported responses are outside this draft. The monitor publishes one sample per rising edge outside reset. Coverage samples the low bit of scl_low and scl. The assertion in requirements.csv is a proposed check only.

No approved baseline. Specification intake, protocol and independent DUT research, trace planning, architecture review and qualification remain pending.

See [block transfers](block_api.md) for extended behavior.
