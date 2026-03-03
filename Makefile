SHELL := /bin/zsh
ROOT := /Users/martinforsstedt/Documents/Develop/daw
ENGINE_DYLIB := $(ROOT)/target/debug/libengine_ffi.dylib

.PHONY: dev dev-full watch app build-engine test

build-engine:
	cargo build -p engine_ffi

watch:
	cargo watch -w crates -x "build -p engine_ffi"

app: build-engine
	@set -e; \
	cd apps/macos; \
	APP_BIN="$$(swift build --show-bin-path)/DAWApp"; \
	echo "Launching $$APP_BIN"; \
	DAW_ENGINE_FFI_DYLIB=$(ENGINE_DYLIB) open "$$APP_BIN"

dev: build-engine
	@set -e; \
	(cargo watch -w crates -x "build -p engine_ffi") & WATCH_PID=$$!; \
	cleanup() { kill $$WATCH_PID 2>/dev/null || true; }; \
	trap cleanup EXIT INT TERM; \
	cd apps/macos; \
	APP_BIN="$$(swift build --show-bin-path)/DAWApp"; \
	echo "Launching $$APP_BIN"; \
	DAW_ENGINE_FFI_DYLIB=$(ENGINE_DYLIB) open "$$APP_BIN"; \
	echo "Dev mode active. Keep this terminal open for Rust auto-rebuilds."; \
	echo "Press Ctrl+C to stop."; \
	wait $$WATCH_PID

test:
	cargo test --workspace

dev-full: build-engine
	@set -e; \
	(cargo watch -w crates -x "build -p engine_ffi") & RUST_WATCH_PID=$$!; \
	cleanup() { kill $$RUST_WATCH_PID 2>/dev/null || true; }; \
	trap cleanup EXIT INT TERM; \
	cd apps/macos; \
	APP_BIN="$$(swift build --show-bin-path)/DAWApp"; \
	echo "Launching $$APP_BIN"; \
	DAW_ENGINE_FFI_DYLIB=$(ENGINE_DYLIB) open "$$APP_BIN"; \
	LAST_MTIME="$$(find Sources Tests Package.swift -type f -name '*.swift' -o -name 'Package.swift' | xargs stat -f '%m' | sort -nr | head -n1)"; \
	echo "Swift watcher active (poll 1s)."; \
	while true; do \
		sleep 1; \
		CURRENT_MTIME="$$(find Sources Tests Package.swift -type f -name '*.swift' -o -name 'Package.swift' | xargs stat -f '%m' | sort -nr | head -n1)"; \
		if [ "$$CURRENT_MTIME" != "$$LAST_MTIME" ]; then \
			echo "Swift change detected. Rebuilding and relaunching app..."; \
			LAST_MTIME="$$CURRENT_MTIME"; \
			swift build; \
			APP_BIN="$$(swift build --show-bin-path)/DAWApp"; \
			pkill -f "$$APP_BIN" 2>/dev/null || true; \
			DAW_ENGINE_FFI_DYLIB=$(ENGINE_DYLIB) open "$$APP_BIN"; \
		fi; \
	done
