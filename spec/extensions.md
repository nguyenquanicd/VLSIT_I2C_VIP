# I2C · SMBus command transport, Host Notify, Alert Response, PEC and RC timing

## API

Call smbus(op,target,cmd,outgoing,use_pec,incoming,status). Select QUICK_READ/WRITE, SEND_BYTE, RECEIVE_BYTE, READ_BYTE/WORD, WRITE_BYTE/WORD, PROCESS_CALL, BLOCK_READ/WRITE, BLOCK_PROCESS_CALL, HOST_NOTIFY or ALERT_RESPONSE. SEND_BYTE takes its byte from cmd. For Host Notify target is the notifying address. Supply word data in low-byte-first order. Block count is inserted or decoded. PEC mismatch sets status 5. i2c_rc_if models a separate line using the resolved low request and a selectable pull resistance. Instantiate it for SDA and SCL.

## Integration limits

Provide the actual inventory for silent devices. Serialize updates to the inventory while discovery is in progress.

Use the updated sim/i2c_vip.f from the repository root with UVM compiled first. Additional standalone interfaces and modules require explicit instantiation. The default UVM agent does not automatically enable them. Run standalone tasks only while their pins have no other active driver. Provide external reset and timeout handling.

## Source map

- [hdl/i2c_advanced.sv](../hdl/i2c_advanced.sv)
- [hdl/i2c_responder_if.sv](../hdl/i2c_responder_if.sv)
- [hdl/i2c_if.sv](../hdl/i2c_if.sv)
- [hdl/i2c_block.svh](../hdl/i2c_block.svh)

## Reference and evidence

Design reference — SMBus 3.2 and NXP UM10204. Development source only. Simulation, conformance, coverage, mutation and independent RTL qualification are NOT_RUN. Never substitute these stimulus utilities for a separately sourced RTL DUT.


## Timed SMBus, ARP discovery and named device commands

See the [profile API and configuration](profiles.md). Runtime qualification is deferred.


## SMBus ARP candidate probing and address allocation

See the [advanced mode API and configuration](modes.md). Runtime qualification is deferred.


## Inventory-based SMBus ARP without candidate probes

See the [combined mode API](combinations.md). Runtime qualification is deferred.


## SMBus ARP responder with UDID arbitration

See the [peer and monitor API](peer_modes.md). Runtime qualification is deferred.
