//! Use the public Lua host and a local server with no network dependencies.
use super::*;
use std::{
    io::{BufRead, BufReader, Read, Write},
    net::{TcpListener, TcpStream},
    sync::{
        Arc,
        atomic::{AtomicBool, Ordering},
    },
    time::Duration,
};

fn respond(stream: &mut TcpStream) {
    stream
        .set_read_timeout(Some(Duration::from_secs(3)))
        .unwrap();
    let mut reader = BufReader::new(&mut *stream);
    let mut request = String::new();
    reader.read_line(&mut request).unwrap();
    if request.is_empty() {
        return;
    }
    let mut length = 0;
    loop {
        let mut header = String::new();
        reader.read_line(&mut header).unwrap();
        if header.trim().is_empty() {
            break;
        }
        if let Some(value) = header.to_ascii_lowercase().strip_prefix("content-length: ") {
            length = value.trim().parse::<usize>().unwrap();
        }
    }
    assert!(length < 1024);
    let mut body = vec![0; length];
    reader.read_exact(&mut body).unwrap();
    let mut fields = request.split_ascii_whitespace();
    let method = fields.next().unwrap();
    let path = fields.next().unwrap();
    let (status, payload, headers): (&str, &[u8], &str) = match (method, path) {
        ("POST", "/echo" | "/echo?x=a%20b") | ("PATCH", "/echo?x=a%20b") => ("200 OK", &body, ""),
        ("GET", "/data.json") => ("200 OK", br#"{"remote":true}"#, ""),
        ("GET", "/data.csv") => ("200 OK", b"name,id\r\nRemote,007\r\n", ""),
        ("GET", "/redirect") => ("302 Found", b"", "Location: /data.json\r\n"),
        _ => ("404 Not Found", b"missing", ""),
    };
    write!(stream,"HTTP/1.1 {status}\r\nContent-Type: application/json\r\nX-Test: yes\r\n{headers}Content-Length: {}\r\nConnection: close\r\n\r\n",payload.len()).unwrap();
    // Clients can close the connection on a configured body size limit.
    let _ = stream.write_all(payload);
}

#[test]
fn local_files_csv_json_yaml_toml_and_http() {
    let root = Workspace::new();
    root.write(
        "settings.json",
        br#"{"name":"local","empty":[],"none":null}"#,
    );
    root.write("settings.yaml", "name: yaml\ncount: 3\n");
    root.write("settings.toml", "name = 'toml'\ncount = 4\n");
    root.write(
        "data.csv",
        "\u{feff}name,id,note\r\n\"Ada, L\",0012,\"say \"\"hi\"\"\r\nagain\"\r\n",
    );
    root.write("people.csv", "name,id\nAda,0012\nMilo,0042\n");
    root.write("note.txt", b"raw\0bytes");
    let socket = TcpListener::bind(("127.0.0.1", 0)).unwrap();
    let addr = socket.local_addr().unwrap();
    let done = Arc::new(AtomicBool::new(false));
    let stop = done.clone();
    let server = std::thread::spawn(move || {
        for peer in socket.incoming() {
            if done.load(Ordering::Acquire) {
                break;
            }
            respond(&mut peer.unwrap());
        }
    });
    let body = include_str!("data.lua").replace("PORT", &addr.port().to_string());
    let file = format!(
        "local TEST_DIR = {}\n{body}",
        serde_json::to_string(root.0.path()).unwrap()
    );
    root.write("api.lua", file);
    let result = root
        .app(HOST)
        .args(["api.lua", "--no-watch"])
        .env("NO_PROXY", "127.0.0.1")
        .env("no_proxy", "127.0.0.1")
        .output()
        .unwrap();
    stop.store(true, Ordering::Release);
    let _ = TcpStream::connect(addr);
    server.join().unwrap();
    let first = String::from_utf8_lossy(&result.stdout);
    assert!(
        result.status.success(),
        "{first} {}",
        String::from_utf8_lossy(&result.stderr)
    );
    let msg: Json = serde_json::from_str(first.lines().next().unwrap()).unwrap();
    assert_eq!(msg["type"], "ready", "{msg}");
}
