# Arbitration and address polling

Use i2c_retry_combined_seq or the direct retry_combined interface task. Build the same address, direction, length and payload queues as for [combined transfers](combined_transfer.md). The original combined_transfer remains a single attempt. Observe the bus from idle before the first START. Connect open-drain drivers with pull-ups and keep other controllers active after arbitration loss.

~~~systemverilog
  import i2c_vip_pkg::*;
  task automatic transaction(i2c_agent agent);
    i2c_retry_combined_seq s=new();
    s.command.p_addresses='{7'h50,7'h50};
    s.command.p_ten='{0,0}; s.command.p_reads='{0,1};
    s.command.p_lengths='{1,4}; s.command.p_outgoing='{8'h20};
    s.command.p_budget=20000; s.command.p_backoff='{3,11,23};
    s.command.p_retry_address_nack=1; s.command.p_allow_replay=0;
    s.start(agent.sequencer);
    $display("status %0d attempts %p segments %p",s.command.status,
             s.command.p_results,s.command.p_segments);
  endtask
~~~

The example writes a pointer and requests four bytes. The first attempt needs two consecutive free samples. After losing arbitration the controller releases both lines without issuing STOP. A retry waits for the bus to be free for two samples plus the corresponding backoff entry. The example permits up to four attempts with free intervals of 2, 5, 13 and 25 falling reference edges. A busy sample restarts the free interval. Choose different schedules for competing controllers. Backoff does not guarantee fairness.

## Replay policy

* A new attempt always starts at the first address. An empty backoff queue disables retries. Address NACK polling requires retry_address_nack. Data NACK is terminal. Unknown line samples in the combined transmit and ACK phases report status 5 and do not count as arbitration loss.
* The default allow_replay value of zero stops retries after the first full address acknowledgement, even for an empty write or the selection prefix of a ten-bit read. The example therefore cannot replay the pointer write after losing arbitration on the read. Set allow_replay only when repeating the entire chain is safe. Earlier target side effects persist. Queue sufficient responder policies for all attempts.
* The positive budget counts rising reference edges across bus acquisition, backoff, stretching and transfers. Set the UVM watchdog above this budget. Reset, timeout, invalid arguments and line errors end the service. Request [bounded bus clear](bounded_bus_clear.md) explicitly after quiescing other controllers.

## Results

results, segments and elapsed_ticks are parallel queues of attempt status, completed segment count and consumed clock ticks. Invalid arguments produce no attempt. A timed-out acquisition can have zero segments. incoming, counts and completed describe only the last attempt. Check UVM completion before consuming outputs. Status values follow combined_transfer. The retry policy applies to mixed I2C chains only. SMBus commands retain their own deadlines and PEC handling.

Static compilation only. Functional qualification is pending.

## High-speed retry

See [Retry mixed I2C transfers with a fresh High-speed master code](hs_retry.md). Runtime qualification remains NOT_RUN.

## Wired-AND controller clock synchronization

Call `i2c_if.configure_clock_synchronization(low_time, high_time)` on each participating open-drain controller to enable SCL synchronization for data and ACK bits. The two positive times are each controller's nominal periods. The default is disabled. Pass zero for both times to select the reference-tick waveform. START, Repeated START and STOP setup continue to use the existing `phase_ticks` configuration.

Each controller keeps SCL low until its own LOW period has elapsed, then waits for the resolved rising edge so a slower controller or target stretch can extend the bit. It samples SDA just after that edge. If a peer pulls SCL low before the local HIGH time has elapsed, the controller joins the new LOW phase immediately. Thus the bus LOW time follows the longest local LOW period, and the HIGH time follows the shortest one. A controller that loses arbitration during HIGH releases the bus before it can drive the next falling edge.

The same timed bit path serves I2C reads, writes, combined transfers and SMBus commands. Scheduled SMBus extra LOW time is added after the nominal local LOW period. High-speed transfers apply synchronization during the `00001xxx` master-code preamble and use the configured `hs_ticks` cadence after it. Set the bit timing at setup and keep the call or sequence deadline long enough for stretching and competing controllers. Runtime qualification remains NOT_RUN.

[NXP UM10204, clock synchronization and arbitration](https://community.nxp.com/pwmxy87654/attachments/pwmxy87654/other/18306/1/UM10204_I2CSpec.pdf?inline=true#page=11)

## Combined retry with PEC

See [Retain PEC through retries of combined I2C segment lists](retry_pec.md). Runtime qualification remains NOT_RUN.
