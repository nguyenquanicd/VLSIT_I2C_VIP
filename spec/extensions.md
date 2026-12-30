# I2C · SMBus command transport, Host Notify, Alert Response, PEC and RC timing

## API

Call smbus(op,target,cmd,outgoing,use_pec,incoming,status). Select QUICK_READ/WRITE, SEND_BYTE, RECEIVE_BYTE, READ_BYTE/WORD, WRITE_BYTE/WORD, PROCESS_CALL, BLOCK_READ/WRITE, BLOCK_PROCESS_CALL, HOST_NOTIFY or ALERT_RESPONSE. SEND_BYTE takes its byte from cmd. For Host Notify target is the notifying address. Supply word data in low-byte-first order. Block count is inserted or decoded. PEC mismatch sets status 5. i2c_rc_if models a separate line using the resolved low request and a selectable pull resistance. Instantiate it for SDA and SCL.

## Integration limits

Use an external watchdog and mode clock. Address resolution policy, manufacturer command semantics and board-specific electrical parameters are external.

Use the updated sim/i2c_vip.f from the repository root with UVM compiled first. Additional standalone interfaces and modules require explicit instantiation. The default UVM agent does not automatically enable them. Run standalone tasks only while their pins have no other active driver. Provide external reset and timeout handling.

## Source map

- [hdl/i2c_advanced.sv](../hdl/i2c_advanced.sv)
- [hdl/i2c_responder_if.sv](../hdl/i2c_responder_if.sv)
- [hdl/i2c_if.sv](../hdl/i2c_if.sv)
- [hdl/i2c_block.svh](../hdl/i2c_block.svh)

## Reference and evidence

Design reference — SMBus 3.2 and NXP UM10204. Development source only. Simulation, conformance, coverage, mutation and independent RTL qualification are NOT_RUN. Never substitute these stimulus utilities for a separately sourced RTL DUT.
