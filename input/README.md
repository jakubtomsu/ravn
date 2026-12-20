# RAVN Input

High level keyboard/mouse/gamepad input package, it processed the input events from platform package into a more flexible API.
Includes input buffering. The state is fully static and simply copyable, so saving and restoring is trivial.

Basic usage:
- `input.update(delta)` every frame
- `input.apply_event(event)` in platform event polling loop
Then you can use `button_down/pressed/released` etc anywhere in the app.

