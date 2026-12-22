package hot_step_example

import "core:log"
import "base:runtime"

main :: proc() {}

App_Desc :: struct {
	message: string,
}

@(export)
_app_desc := App_Desc{message = "Hello from the hot module"}

@(export)
_hot_step :: proc "contextless" (data: rawptr, desc: rawptr) -> rawptr {
	context = runtime.default_context()
	_ = data
	app := cast(^App_Desc)desc
	log.info(app.message)
	return nil
}
