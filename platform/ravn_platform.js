"use strict";

(function() {
    class RavnPlatformInterface {
        constructor(mem) {
            this.mem = mem;
            this.lastPaste = "";
        }

        getInterface() {
            return {
                init: (canvas_name_ptr, canvas_name_len) => {
                    const name = this.mem.loadString(canvas_name_ptr, canvas_name_len);
                    const canvas = document.querySelector(name);
                    if (!canvas) return;

                    // Disable the menu on the canvas specifically
                    canvas.addEventListener('contextmenu', (event) => {
                        event.preventDefault();
                    });

                    window.addEventListener("paste", (e) => {
                        const text = e.clipboardData ? e.clipboardData.getData("text/plain") : "";
                        lastPaste = encoder.encode(text);
                    });
                },

                set_pointer_lock: (canvas_name_ptr, canvas_name_len, lock) => {
                    const name = this.mem.loadString(canvas_name_ptr, canvas_name_len);
                    const canvas = document.querySelector(name);

                    if (!canvas) {
                        console.error(`Ravn set_pointer_lock: Canvas "${name}" not found.`);
                        return;
                    }

                    if (lock) {
                        canvas.requestPointerLock({
                            unadjustedMovement: true, // raw, no acceleration
                        });
                    } else {
                        if (document.pointerLockElement === canvas) {
                            document.exitPointerLock();
                        }
                    }
                },

                get_pointer_lock: (canvas_name_ptr, canvas_name_len) => {
                    const name = this.mem.loadString(canvas_name_ptr, canvas_name_len);
                    const canvas = document.querySelector(name);
                    return document.pointerLockElement === canvas;
                },

                set_document_title: (titlePtr, titleLen) => {
                    document.title = this.mem.loadString(titlePtr, titleLen);
                },

                set_cursor: (canvasPtr, canvasLen, cursorPtr, cursorLen) => {
                    const canvas = document.querySelector(this.mem.loadString(canvasPtr, canvasLen));
                    if (canvas) {
                        canvas.style.cursor = this.mem.loadString(cursorPtr, cursorLen);
                    }
                },

                open_url: (urlPtr, urlLen) => {
                    const url = this.mem.loadString(urlPtr, urlLen);
                    window.open(url, "_blank", "noopener,noreferrer");
                },

                is_focused: () => {
                    return document.hasFocus() ? 1 : 0;
                },

                is_hidden: () => {
                    return document.hidden ? 1 : 0;
                },

                clipboard_write: (ptr, len) => {
                    if (!navigator.clipboard || !navigator.clipboard.writeText) {
                        return 0;
                    }
                    const text = this.mem.loadString(ptr, len);
                    navigator.clipboard.writeText(text).catch(() => {});
                    return 1;
                },

                last_paste_len: () => {
                    return this.lastPaste.length;
                },

                last_paste_copy: (dstPtr, cap) => {
                    const count = Math.min(this.lastPaste.length, cap);
                    if (count <= 0) return 0;
                    const dst = new Uint8Array(this.mem.memory.buffer, dstPtr, count);
                    dst.set(this.lastPaste.subarray(0, count));
                    return count;
                },

                set_gamepad_rumble: (index, left, right, durationMs) => {
                    const gamepads = navigator.getGamepads ? navigator.getGamepads() : [];
                    const gp = gamepads[index];
                    const actuator = gp && gp.vibrationActuator;
                    if (!actuator || !actuator.playEffect) {
                        return 0;
                    }
                    actuator.playEffect("dual-rumble", {
                        startDelay: 0,
                        duration: durationMs,
                        strongMagnitude: left,
                        weakMagnitude: right,
                    }).catch(() => {});
                    return 1;
                }

            }
        };
    }

    window.odin = window.odin || {};
    window.odin.RavnPlatformInterface = RavnPlatformInterface;
})();