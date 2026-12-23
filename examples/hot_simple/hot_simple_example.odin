package hot_simple_example

import "core:fmt"
import "core:time"
import "../../util"

// Only required for test infrastructure in ravn repo. Ignore in your own code.
EXPORT :: #config(EXPORT, true)

state: ^State

State :: struct {
    counter: i32,
}

// Main function in a dynamic library gets executed on entry. However the main loop is elsewhere.
main :: proc() {
    fmt.println("hey main")
    if ODIN_BUILD_MODE == .Executable && ODIN_OS != .JS {
        prev_tick := time.tick_now()
        for {
            curr_tick := time.tick_now()
            step(time.duration_seconds(time.tick_diff(prev_tick, curr_tick))) or_break
            prev_tick = curr_tick
        }
    }
}

// Preform a state exchange.
// NOTE: 'new' can be nil.
// The State hash is checked by the hotreload runner between versions. If you
// accidentally change the data in a way you shouldn't, it's going to fail instead
// of letting it continue with corrupted data.
@(export = EXPORT)
hotreload :: proc "contextless" (new: ^State) -> (old: ^State, h: u64) {
    h = util.hash_type(State)
    old = state
    state = new
    return
}

@(export = EXPORT)
step :: proc(delta64: f64) -> (keep_going: bool) {
    if state == nil {
        state = new(State)
    }

    fmt.println("STEP", state.counter)
    state.counter += 1
    time.sleep(time.Millisecond * 100)

    return true
}
