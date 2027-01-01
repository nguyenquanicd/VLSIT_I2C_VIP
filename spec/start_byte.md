# I2C START byte preamble

Set the optional trailing `start_byte` argument on `combined_transfer`, `retry_combined`, `pointer_transfer`, `general_call`, or `read_device_id`. Set `p_start_byte` for the corresponding UVM service command. The option defaults off.

Before the address phase the controller emits START, byte 01h, a released ninth bit and repeated START. The preamble uses `prefix_ticks`. Standard open-drain payload transfers use the normal reference-tick timing. Seven-bit, ten-bit and mixed repeated-START chains share the same preamble path. If the controller is also configured for High-speed operation, it sends its Hs controller code at prefix timing after the START-byte repeated START, then enters the existing Hs timing path. The optional transfer PEC covers the addressed transfer bytes. The preamble contributes neither bytes nor completed segments to the transfer results.

The controller applies the same deadline and bus-line checking to this preamble as to the rest of the transaction. An unexpected ACK returns status 8 before the address phase. Arbitration loss, an unknown line sample, reset and timeout retain their existing status codes. Retry and page/address polling issue the preamble anew for every separately STARTed attempt.

The responder releases SDA for the ninth bit and waits for repeated START or STOP, without creating an address match. Its `START_BYTE` packet records the observed ninth bit in `side[0]`. The passive `i2c_transfer` sets `start_byte` on the preamble and `after_start_byte` on later segments of that combined bus transaction. It records an unexpected ACK, extra bytes or missing repeated START as malformed preamble framing. The Hs decoder accepts a controller code immediately following a valid START byte.

Runtime qualification is deferred.

[NXP UM10204, sections 3.1.15 and 5.3.2](https://www.nxp.com/docs/en/user-guide/UM10204.pdf#page=18)
