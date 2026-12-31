fn main() -> std::process::ExitCode {
    layercake_engine::worker::run(std::env::args().skip(1).collect()).into()
}
