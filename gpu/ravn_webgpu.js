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
			};
		}
	}

	window.odin = window.odin || {};
	window.odin.RavnGPUInterface = RavnGPUInterface;
})();
