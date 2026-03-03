use std::ffi::{CStr, CString};

use engine_ffi::{
    daw_engine_create, daw_engine_create_ptr, daw_engine_destroy, daw_engine_destroy_ptr,
    daw_engine_export_project_json_ptr, daw_engine_import_project_json_ptr, daw_engine_pop_event_json,
    daw_engine_pop_event_json_ptr,
    daw_engine_process_audio_interleaved_f32, daw_engine_process_control,
    daw_engine_process_control_ptr, daw_engine_send_command_json, daw_engine_send_command_json_ptr,
    daw_engine_tick, daw_engine_tick_ptr,
};

#[test]
fn ffi_can_send_play_and_receive_event() {
    let handle = daw_engine_create(48_000, 128, 2, 2);

    let cmd = CString::new(r#"{"type":"play"}"#).unwrap();
    assert!(daw_engine_send_command_json(handle, cmd.as_ptr()));
    assert!(daw_engine_process_control(handle));
    assert!(daw_engine_tick(handle, 64));

    let mut buffer = vec![0_i8; 1024];
    let len = daw_engine_pop_event_json(handle, buffer.as_mut_ptr(), buffer.len());
    assert!(len > 0);

    let cstr = unsafe { CStr::from_ptr(buffer.as_ptr()) };
    let json = cstr.to_str().unwrap();
    assert!(json.contains("transport_update"));

    daw_engine_destroy(handle);
}

#[test]
fn ffi_process_audio_interleaved_roundtrip() {
    let handle = daw_engine_create(48_000, 4, 2, 2);
    let cmd = CString::new(r#"{"type":"play"}"#).unwrap();
    assert!(daw_engine_send_command_json(handle, cmd.as_ptr()));
    assert!(daw_engine_process_control(handle));

    let input = vec![0.1_f32, 0.2, -0.1, -0.2, 0.3, 0.4, 0.5, 0.6];
    let mut output = vec![0.0_f32; input.len()];
    assert!(daw_engine_process_audio_interleaved_f32(
        handle,
        input.as_ptr(),
        output.as_mut_ptr(),
        4,
        2
    ));
    assert_eq!(input, output);

    daw_engine_destroy(handle);
}

#[test]
fn ffi_ptr_api_send_play_and_pop_event() {
    let handle = daw_engine_create_ptr(48_000, 128, 2, 2);
    let cmd = CString::new(r#"{"type":"play"}"#).unwrap();
    assert!(daw_engine_send_command_json_ptr(handle, cmd.as_ptr()));
    assert!(daw_engine_process_control_ptr(handle));

    let mut buffer = vec![0_i8; 1024];
    assert!(daw_engine_tick_ptr(handle, 64));
    let len = daw_engine_pop_event_json_ptr(handle, buffer.as_mut_ptr(), buffer.len());
    assert!(len > 0);

    daw_engine_destroy_ptr(handle);
}

#[test]
fn ffi_ptr_can_import_and_export_project_json() {
    let handle = daw_engine_create_ptr(48_000, 128, 2, 2);
    let project_json = CString::new(
        r#"{
        "format_version": 1,
        "name": "FFI Project",
        "sample_rate": 48000,
        "tempo_bpm": 120.0,
        "tracks": [],
        "buses": [],
        "routes": []
    }"#,
    )
    .unwrap();
    assert!(daw_engine_import_project_json_ptr(
        handle,
        project_json.as_ptr()
    ));

    let mut buffer = vec![0_i8; 4096];
    let len = daw_engine_export_project_json_ptr(handle, buffer.as_mut_ptr(), buffer.len());
    assert!(len > 0);
    let cstr = unsafe { CStr::from_ptr(buffer.as_ptr()) };
    let json = cstr.to_str().unwrap();
    assert!(json.contains("FFI Project"));

    daw_engine_destroy_ptr(handle);
}

#[test]
fn ffi_ptr_rejects_invalid_project_format_version() {
    let handle = daw_engine_create_ptr(48_000, 128, 2, 2);
    let project_json = CString::new(
        r#"{
        "format_version": 99,
        "name": "Bad Project",
        "sample_rate": 48000,
        "tempo_bpm": 120.0,
        "tracks": [],
        "buses": [],
        "routes": []
    }"#,
    )
    .unwrap();
    assert!(!daw_engine_import_project_json_ptr(
        handle,
        project_json.as_ptr()
    ));

    daw_engine_destroy_ptr(handle);
}

#[test]
fn ffi_can_apply_track_mutation_command_json() {
    let handle = daw_engine_create(48_000, 128, 2, 2);
    let project_json = CString::new(
        r#"{
        "format_version": 1,
        "name": "Mutation",
        "sample_rate": 48000,
        "tempo_bpm": 120.0,
        "tracks": [],
        "buses": [],
        "routes": []
    }"#,
    )
    .unwrap();
    assert!(engine_ffi::daw_engine_import_project_json(
        handle,
        project_json.as_ptr()
    ));

    let cmd = CString::new(
        r#"{"type":"create_track","payload":{"track_id":"track-1","name":"Audio 1","kind":"audio"}}"#,
    )
    .unwrap();
    assert!(daw_engine_send_command_json(handle, cmd.as_ptr()));
    assert!(daw_engine_process_control(handle));

    let mut buffer = vec![0_i8; 8192];
    let mut saw_project_updated = false;
    for _ in 0..4 {
        let len = daw_engine_pop_event_json(handle, buffer.as_mut_ptr(), buffer.len());
        if len == 0 {
            continue;
        }
        let cstr = unsafe { CStr::from_ptr(buffer.as_ptr()) };
        let json = cstr.to_str().unwrap();
        if json.contains("project_updated") && json.contains("Audio 1") {
            saw_project_updated = true;
            break;
        }
    }
    assert!(saw_project_updated);

    daw_engine_destroy(handle);
}
