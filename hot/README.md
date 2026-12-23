# RAVN Hotreload runner

Utility program that compiles and runs your app as a dynamic library and reloads it on changes.

Your app needs to `@export` two procedures for the runner to work:
```odin
State :: struct {
    // All your app state...
}

// Exchange old state with new state. The state pointer can be rawptr.
// Hash is optional, the runner uses it to check for data corruption.
hotreload :: proc "contextless" (new: ^State) -> (old: ^State, h: u64) {
    h = util.hash_type(State)
    old = state
    state = new
    return
}

step :: proc(delta64: f64) -> (keep_going: bool) {
    // Your app
}
```


The recommended usage is to start a new terminal instance for running the app:
```
start odin run ravn/hot -- -run
```
And while that's running, this command compiles a new version of the dynamic lib:
```
hot
```