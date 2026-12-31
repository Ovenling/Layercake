fn main() -> std::process::ExitCode {
    layercake_engine::export::run(std::env::args().skip(1).collect()).into()
}
