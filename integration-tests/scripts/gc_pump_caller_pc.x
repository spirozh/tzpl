-- GC root-scan regression: caller PC across an async pump resume.
--
-- run() holds a runtime-built String only in its registers, then blocks on
-- delayReal. The pump resumes churn while run() is parked, and churn() runs a
-- full collection. run()'s frame is not the top frame then: its stack map is
-- reachable only through the resumed coroutine's caller PC. Without it the
-- frame is skipped, keep is swept, and the final print reads freed memory.
--
-- The strings are built at runtime on purpose: literals live in objConstants
-- and are immortal, so they could not be collected even with the bug.
import clock.*;

async fn churn() Void {
    delayReal(0.05) await;
    gc();
    var i = 0;
    var spray [String] = [];
    while (i < 8) {
        spray push!("B" $ (i toString) $ "BBBBBB");
        i = i + 1;
    }
    "GC-PUMP: churn resumed" println;
    delayReal(0.05) await;     -- a second resume, through the same caller PC
    ((spray length) toString $ " sprays") println;
}

fn run() Void {
    var keep = "A" $ "AAAAAAA";
    churn();                   -- starts, suspends at its own await
    "GC-PUMP: run parked" println;
    delayReal(0.3) await;      -- the pump resumes churn while run is parked
    ("GC-PUMP: keep=[" $ keep $ "]") println;
}

run();
"GC-PUMP: done" println;
