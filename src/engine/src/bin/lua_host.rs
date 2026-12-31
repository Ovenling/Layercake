fn main() -> std::process::ExitCode {
    match layercake_engine::lua::run_host(std::env::args().skip(1).collect()) {
        Ok(status) => std::process::ExitCode::from(status),
        Err(e) => {
            eprintln!("{e}");
            std::process::ExitCode::from(2)
        }
    }
}
