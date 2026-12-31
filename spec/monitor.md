# I2C · START, repeated START and 10-bit segments

## Usage

Publish each segment on STOP or repeated START, with segment number starting at zero. header_ack is active high for acceptance. The repeated read header inherits the preceding 10-bit address. words and ninth preserve payload bytes and raw ACK or NACK bits.

Connect agent.monitor.transfers to a subscriber of i2c_transfer. The existing samples port continues to publish i2c_sample on the reference clock. Set cfg.en_monitor_ap to zero to suppress decoded publication. cfg.en_cov controls pin coverage construction and cfg.trace_en enables transaction logging.

The monitor holds an objection while a transfer is open. Its outstanding_ap publishes the current count, and in_reset records sampled reset state. cfg.drain_time_ns adds phase drain time. cfg.decode_limit defaults to 200000 sample clocks and zero disables expiration. Expiration flushes partial records with malformed set. Sampled reset publishes unfinished records with aborted_by_reset set before clearing the decoder.

For serial links choose a reference rate that resolves every protocol transition. Only the fields visible at sampled edges can be reconstructed.

The base driver calls item_done at completion, including cancellation. The completion enum distinguishes OK, ERROR, ABORTED_BY_RESET and TIMEOUT. The existing status is the BFM return code. Subclasses can override pre_drive, post_drive and post_observe. Payload comparison excludes timing, completion and diagnostic metadata. All scalar and queue payload fields retain physical positions. For a list of fields consult do_compare in the item and monitor sources.

Each published object is a new observation. Call clone() before retaining or modifying a received transaction.

## Integration

Sample resolved open-drain SCL and SDA. The reference must resolve START, STOP and each clock transition.

Use sim/i2c_vip.f from the VIP root with the UVM library available. Instantiate optional interfaces explicitly. Assign one owner per driven signal and provide reset and a testbench timeout.

## Implementation

- [uvm/i2c_agent.svh](../uvm/i2c_agent.svh)
- [uvm/i2c_cfg.svh](../uvm/i2c_cfg.svh)
- [uvm/i2c_driver.svh](../uvm/i2c_driver.svh)
- [uvm/i2c_item.svh](../uvm/i2c_item.svh)
- [uvm/i2c_monitor.svh](../uvm/i2c_monitor.svh)

See [target behavior](peer_modes.md), [combined transfers](combinations.md), [advanced modes](modes.md), [profile API](profiles.md), [earlier extensions](extensions.md), [responder](responder.md) and [transfer tasks](block_api.md).

## Status

Design reference — SMBus 3.2 and NXP UM10204. Runtime qualification is NOT_RUN. Stimulus policies cannot serve as independent RTL DUTs.


## Ten-bit restart association

A ten-bit read header must match the upper bits of the acknowledged prior ten-bit address. Missing lower address bytes after an acknowledged write header, mismatched prefixes and unknown SDA samples are malformed. STOP clears the remembered address.

## Passive SMBus

See [Reconstruct registered SMBus commands and PEC from passive I2C segments](passive_smbus.md). Runtime qualification remains NOT_RUN.

## High-speed combined transfers

See [Run I2C high speed master codes and repeated START transfers in one window](hs_combined.md). Runtime qualification remains NOT_RUN.
