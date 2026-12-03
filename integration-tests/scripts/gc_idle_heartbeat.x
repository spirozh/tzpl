-- Idle-heartbeat GC root-scan regression.
--
-- A blocking await publishes vm.pc_ at op_future_block. After it resolves the
-- main block keeps running, the future's register is reused for a Float, one
-- more burst of allocations arms the next mark cycle, and the block halts.
-- The app then sits idle: the ~20 ms heartbeat starts the cycle and scans the
-- frame op_halt leaves behind. If that scan trusts the stale await PC it
-- traces the Float as an Obj* and faults in TracingGC::step_root_frames.
--
-- The caller passes --wait so the idle heartbeat has time to run, and looks
-- for the marker line to tell a clean scan from a crashed or skipped run.
import clock.*;

delayReal(0.05) await;
let z = 2.5 * 2.0;
z println;
let big = (1..20000) toList;
big length println;
"GC-IDLE-HEARTBEAT: no crash" println;
