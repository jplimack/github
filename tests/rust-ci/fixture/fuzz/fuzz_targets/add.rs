#![no_main]

use libfuzzer_sys::fuzz_target;

fuzz_target!(|data: (u8, u8)| {
    let _ = rust_ci_fixture::add(u32::from(data.0), u32::from(data.1));
});
