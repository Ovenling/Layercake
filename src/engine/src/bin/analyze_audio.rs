fn main() -> std::process::ExitCode {
    if let Err(e) = layercake_engine::analyze_audio(std::env::args().skip(1).collect()) {
        eprintln!("{e}");
        return std::process::ExitCode::FAILURE;
    }
    std::process::ExitCode::SUCCESS
}
