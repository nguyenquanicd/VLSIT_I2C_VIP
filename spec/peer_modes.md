# I2C · SMBus ARP responder with UDID arbitration

## Usage

Enable arp_enabled on a seven-bit peer and configure its 128-bit udid. Set arp_valid and address for an existing assignment. The target processes Prepare, Reset, Get UDID and Assign Address with PEC. A contender that loses open-drain arbitration releases SDA. Successful assignment sets arp_valid and arp_resolved. The responder stretches SCL while awaiting an ordinary blocking reply.

## Integration

Connect resolved open-drain lines with pull-ups. Give each target a distinct UDID and reserve the ARP address.

Use sim/i2c_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [hdl/i2c_responder_if.sv](../hdl/i2c_responder_if.sv)

See [combined transfers](combinations.md), [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SMBus 3.2 and NXP UM10204. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.

## Mixed-address transactions

See [repeated START chains, per-byte stretching and NACK control](combined_transfer.md).

## SMBus transactions

See [SMBus command and target integration](smbus.md) for block counts, PEC, 32-bit and 64-bit operations, Host Notify, alert arbitration and ticket timing.

## Arbitration and polling

See [bounded retry of mixed I2C chains](retries.md) for backoff schedules, address polling and replay restrictions.

## Pointer-based target

See [register and EEPROM policies](pointer_target.md) for immediate writes, repeated START reads, page programming and ACK polling.
