# RAVN Audio Engine

Implements a real-time audio engine/mixer with a high-level API.

Basic usage:
- `create_resource`: loads an audio asset from file or memory
- `create_sound`: instantiates the resource as a mixed playable sound. Starts automatically and gets cleaned up once it finishes. Creation overhead is minimal.
