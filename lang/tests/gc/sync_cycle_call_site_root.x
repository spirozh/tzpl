-- A full tracing cycle started from inside a builtin (gc()) runs while the
-- calling frame is executing, so its live registers must be scanned with the
-- CALL SITE's stack map -- the one op_call_primitive publishes as
-- syncCallerPC_ -- not with vm.pc_, which names an instruction the frame has
-- long since executed past.
--
-- In build(), the loop's backjump safepoint publishes a map listing r1 (the
-- String array) as a live ref. The block then ends, r1 is reused for the Float
-- 5.0, and gc() is called:
--
--     26  SAFEPOINT              ; refs: [r1]
--     29  LOAD_FLOAT r1  ; 5.0                 <- r1 is now a Float
--     32  CALL_PRIM  r2, r0, r2  ; gc()
--
-- Scanning r1 with the loop's map traces the bits of 5.0 as an Obj* and faults
-- in TracingGC::step_root_frames. With the call-site map (empty ref set -- z is
-- a Float) the cycle is clean.
fn build(n Int) Int {
    {
        var keep [String] = [];
        var i = 0;
        while (i < n) { keep push!(i toString); i = i + 1; }
    }
    let z = 2.5 * 2.0;
    gc();
    z toInt
}

build(5000) println;
