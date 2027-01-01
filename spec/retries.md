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

## Combined retry with PEC

See [Retain PEC through retries of combined I2C segment lists](retry_pec.md). Runtime qualification remains NOT_RUN.
