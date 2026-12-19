(function () {
	class RavnGPUInterface {
		constructor(wgpu) {
			this.wgpu = wgpu;
			this.adapter = 0;
			this.device = 0;
		}

		async init(requiredFeatures, requiredLimits) {
			if (!navigator.gpu) {
				console.error("WebGPU is not supported");
				return false;
			}

			const adapter = await navigator.gpu.requestAdapter({
				powerPreference: "high-performance",
			});
			if (!adapter) {
				console.error("Failed to get WebGPU adapter");
				return false;
			}

			const desc = {};
			if (requiredFeatures?.length) desc.requiredFeatures = requiredFeatures;
			if (requiredLimits) desc.requiredLimits = requiredLimits;

			const device = await adapter.requestDevice(desc);
			device.lost.then((info) => {
				console.error(`WebGPU device lost (${info.reason}): ${info.message}`);
			});
			device.onuncapturederror = (e) => {
				console.error("WebGPU error:", e.error.message);
			};

			this.adapter = this.wgpu.adapters.create(adapter);
			this.device = this.wgpu.devices.create(device);
			return true;
		}

		getInterface() {
			return {
				get_adapter: () => this.adapter,
				get_device: () => this.device,
				get_preferred_canvas_format: () => {
					const format = navigator.gpu?.getPreferredCanvasFormat();
					console.log("WGPU preferred canvas format:", format);
					switch (format) {
					case "rgba8unorm": return 1;
					case "bgra8unorm": return 2;
					default:           return 0;
					}
				},
			};
		}
	}

	window.odin = window.odin || {};
	window.odin.RavnGPUInterface = RavnGPUInterface;
})();
