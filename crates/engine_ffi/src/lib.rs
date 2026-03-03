use std::{ffi::CStr, os::raw::c_char, ptr};

use audio_core::{AudioDeviceConfig, Engine, EngineCommand};
use crossbeam_channel::{unbounded, Receiver, Sender};

#[repr(C)]
#[derive(Clone, Copy)]
pub struct EngineHandle {
    inner: *mut EngineRuntime,
}

struct EngineRuntime {
    engine: Engine,
    command_tx: Sender<EngineCommand>,
    event_rx: Receiver<audio_core::EngineEvent>,
}

#[no_mangle]
pub extern "C" fn daw_engine_create(
    sample_rate: u32,
    buffer_size: u32,
    input_channels: u16,
    output_channels: u16,
) -> EngineHandle {
    let (command_tx, command_rx) = unbounded();
    let (event_tx, event_rx) = unbounded();

    let config = AudioDeviceConfig {
        sample_rate,
        buffer_size,
        input_channels,
        output_channels,
    };

    let engine = Engine::new(config, command_rx, event_tx);
    let runtime = Box::new(EngineRuntime {
        engine,
        command_tx,
        event_rx,
    });

    EngineHandle {
        inner: Box::into_raw(runtime),
    }
}

#[no_mangle]
pub extern "C" fn daw_engine_create_ptr(
    sample_rate: u32,
    buffer_size: u32,
    input_channels: u16,
    output_channels: u16,
) -> *mut std::ffi::c_void {
    let handle = daw_engine_create(sample_rate, buffer_size, input_channels, output_channels);
    handle.inner.cast()
}

#[no_mangle]
pub extern "C" fn daw_engine_destroy(handle: EngineHandle) {
    if !handle.inner.is_null() {
        // SAFETY: pointer was allocated in daw_engine_create and is consumed exactly once here.
        unsafe {
            drop(Box::from_raw(handle.inner));
        }
    }
}

#[no_mangle]
pub extern "C" fn daw_engine_destroy_ptr(handle: *mut std::ffi::c_void) {
    daw_engine_destroy(EngineHandle {
        inner: handle.cast(),
    });
}

#[no_mangle]
pub extern "C" fn daw_engine_send_command_json(
    handle: EngineHandle,
    command_json: *const c_char,
) -> bool {
    if handle.inner.is_null() || command_json.is_null() {
        return false;
    }

    // SAFETY: both pointers were validated for null above and are expected to remain valid for this call.
    let runtime = unsafe { &mut *handle.inner };
    // SAFETY: command_json points to a NUL-terminated string from caller.
    let json = unsafe { CStr::from_ptr(command_json) };
    let Ok(json_str) = json.to_str() else {
        return false;
    };

    let Ok(command) = serde_json::from_str::<EngineCommand>(json_str) else {
        return false;
    };

    runtime.command_tx.send(command).is_ok()
}

#[no_mangle]
pub extern "C" fn daw_engine_send_command_json_ptr(
    handle: *mut std::ffi::c_void,
    command_json: *const c_char,
) -> bool {
    daw_engine_send_command_json(
        EngineHandle {
            inner: handle.cast(),
        },
        command_json,
    )
}

#[no_mangle]
pub extern "C" fn daw_engine_process_control(handle: EngineHandle) -> bool {
    if handle.inner.is_null() {
        return false;
    }
    // SAFETY: pointer validated for null above.
    let runtime = unsafe { &mut *handle.inner };
    runtime.engine.process_control();
    true
}

#[no_mangle]
pub extern "C" fn daw_engine_process_control_ptr(handle: *mut std::ffi::c_void) -> bool {
    daw_engine_process_control(EngineHandle {
        inner: handle.cast(),
    })
}

#[no_mangle]
pub extern "C" fn daw_engine_tick(handle: EngineHandle, samples: u64) -> bool {
    if handle.inner.is_null() {
        return false;
    }
    // SAFETY: pointer validated for null above.
    let runtime = unsafe { &mut *handle.inner };
    runtime.engine.tick(samples);
    true
}

#[no_mangle]
pub extern "C" fn daw_engine_tick_ptr(handle: *mut std::ffi::c_void, samples: u64) -> bool {
    daw_engine_tick(
        EngineHandle {
            inner: handle.cast(),
        },
        samples,
    )
}

#[no_mangle]
pub extern "C" fn daw_engine_process_audio_interleaved_f32(
    handle: EngineHandle,
    input: *const f32,
    output: *mut f32,
    frame_count: usize,
    channels: usize,
) -> bool {
    if handle.inner.is_null() || input.is_null() || output.is_null() || channels == 0 {
        return false;
    }

    // SAFETY: pointer validated for null above.
    let runtime = unsafe { &mut *handle.inner };
    let sample_count = match frame_count.checked_mul(channels) {
        Some(v) => v,
        None => return false,
    };

    // SAFETY: caller guarantees input/output buffers are at least sample_count elements long.
    let in_interleaved = unsafe { std::slice::from_raw_parts(input, sample_count) };
    // SAFETY: caller guarantees input/output buffers are at least sample_count elements long.
    let out_interleaved = unsafe { std::slice::from_raw_parts_mut(output, sample_count) };

    let mut in_planar = vec![vec![0.0_f32; frame_count]; channels];
    let mut out_planar = vec![vec![0.0_f32; frame_count]; channels];
    for frame in 0..frame_count {
        for ch in 0..channels {
            in_planar[ch][frame] = in_interleaved[frame * channels + ch];
        }
    }

    let in_refs: Vec<&[f32]> = in_planar.iter().map(Vec::as_slice).collect();
    let mut out_refs: Vec<&mut [f32]> = out_planar.iter_mut().map(Vec::as_mut_slice).collect();
    runtime
        .engine
        .process_audio_block(&in_refs, &mut out_refs, frame_count);

    for frame in 0..frame_count {
        for ch in 0..channels {
            out_interleaved[frame * channels + ch] = out_planar[ch][frame];
        }
    }

    true
}

#[no_mangle]
pub extern "C" fn daw_engine_process_audio_interleaved_f32_ptr(
    handle: *mut std::ffi::c_void,
    input: *const f32,
    output: *mut f32,
    frame_count: usize,
    channels: usize,
) -> bool {
    daw_engine_process_audio_interleaved_f32(
        EngineHandle {
            inner: handle.cast(),
        },
        input,
        output,
        frame_count,
        channels,
    )
}

#[no_mangle]
pub extern "C" fn daw_engine_pop_event_json(
    handle: EngineHandle,
    out_buf: *mut c_char,
    out_buf_len: usize,
) -> usize {
    if handle.inner.is_null() || out_buf.is_null() || out_buf_len == 0 {
        return 0;
    }

    // SAFETY: pointer validated for null above.
    let runtime = unsafe { &mut *handle.inner };
    let Ok(event) = runtime.event_rx.try_recv() else {
        return 0;
    };

    let Ok(json) = serde_json::to_string(&event) else {
        return 0;
    };

    let bytes = json.as_bytes();
    let copy_len = bytes.len().min(out_buf_len.saturating_sub(1));

    // SAFETY: out_buf points to writable memory of at least out_buf_len bytes.
    unsafe {
        ptr::copy_nonoverlapping(bytes.as_ptr(), out_buf as *mut u8, copy_len);
        *out_buf.add(copy_len) = 0;
    }

    copy_len
}

#[no_mangle]
pub extern "C" fn daw_engine_pop_event_json_ptr(
    handle: *mut std::ffi::c_void,
    out_buf: *mut c_char,
    out_buf_len: usize,
) -> usize {
    daw_engine_pop_event_json(
        EngineHandle {
            inner: handle.cast(),
        },
        out_buf,
        out_buf_len,
    )
}

#[no_mangle]
pub extern "C" fn daw_engine_import_project_json(
    handle: EngineHandle,
    project_json: *const c_char,
) -> bool {
    if handle.inner.is_null() || project_json.is_null() {
        return false;
    }

    // SAFETY: pointers are validated for null and expected valid for this call.
    let runtime = unsafe { &mut *handle.inner };
    // SAFETY: project_json points to a NUL-terminated string from caller.
    let json = unsafe { CStr::from_ptr(project_json) };
    let Ok(json_str) = json.to_str() else {
        return false;
    };

    runtime.engine.load_project_json(json_str).is_ok()
}

#[no_mangle]
pub extern "C" fn daw_engine_import_project_json_ptr(
    handle: *mut std::ffi::c_void,
    project_json: *const c_char,
) -> bool {
    daw_engine_import_project_json(
        EngineHandle {
            inner: handle.cast(),
        },
        project_json,
    )
}

#[no_mangle]
pub extern "C" fn daw_engine_export_project_json(
    handle: EngineHandle,
    out_buf: *mut c_char,
    out_buf_len: usize,
) -> usize {
    if handle.inner.is_null() || out_buf.is_null() || out_buf_len == 0 {
        return 0;
    }

    // SAFETY: pointer validated for null above.
    let runtime = unsafe { &mut *handle.inner };
    let Some(json) = runtime.engine.export_project_json() else {
        return 0;
    };

    let bytes = json.as_bytes();
    let copy_len = bytes.len().min(out_buf_len.saturating_sub(1));

    // SAFETY: out_buf points to writable memory of at least out_buf_len bytes.
    unsafe {
        ptr::copy_nonoverlapping(bytes.as_ptr(), out_buf as *mut u8, copy_len);
        *out_buf.add(copy_len) = 0;
    }

    copy_len
}

#[no_mangle]
pub extern "C" fn daw_engine_export_project_json_ptr(
    handle: *mut std::ffi::c_void,
    out_buf: *mut c_char,
    out_buf_len: usize,
) -> usize {
    daw_engine_export_project_json(
        EngineHandle {
            inner: handle.cast(),
        },
        out_buf,
        out_buf_len,
    )
}
