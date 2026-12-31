//! HTTP helpers and asset downloads share timeouts, verified TLS and a
//! redirect policy which never sends a secure request to a plaintext URL.
use super::*;
use curl::easy::{Easy, List};
use std::{io::Write, time::Duration};
use url::Url;

pub(super) struct Request {
    url: Url,
    method: String,
    pub headers: Vec<(String, String)>,
    body: Vec<u8>,
    pub limit: u64,
    pub timeout: Duration,
    follow: bool,
}
pub(super) struct Response {
    pub status: u32,
    reason: String,
    url: Url,
    headers: Vec<(String, String)>,
}

fn token(t: &str) -> bool {
    !t.is_empty()
        && t.bytes()
            .all(|c| c.is_ascii_alphanumeric() || b"!#$%&'*+-.^_\x60|~".contains(&c))
}
fn validate(url: &Url) -> Result<()> {
    if !matches!(url.scheme(), "http" | "https") || url.host().is_none() {
        return Err("http URL must use HTTP(S) and include a host".into());
    }
    Ok(())
}
fn failed(e: curl::Error) -> String {
    if e.is_operation_timedout() {
        "HTTP request timed out".into()
    } else {
        format!("HTTP request failed: {e}")
    }
}
impl Request {
    pub fn new(url: Url) -> Self {
        Self {
            url,
            method: "GET".into(),
            body: vec![],
            headers: vec![],
            limit: 64 << 20,
            timeout: Duration::from_secs(30),
            follow: true,
        }
    }
    fn parse(l: &Stack<'_>, name: &str) -> Result<Self> {
        let mut url = String::new();
        let mut body = vec![];
        let i = match l.kind(1) {
            TABLE => 1,
            STRING => {
                url = l.utf8(1)?.to_owned();
                if l.kind(2) == STRING {
                    body = l.string(2).slice().to_vec();
                }
                if l.kind(2) == TABLE {
                    2
                } else if l.kind(3) == TABLE {
                    3
                } else if l.kind(2) <= NIL || l.kind(2) == STRING {
                    0
                } else {
                    return Err("http options must be a table".into());
                }
            }
            _ => return Err("http request requires a URL or options table".into()),
        };
        let mut method = "GET".to_owned();
        if i != 0 {
            for (key, field) in [(c"url", &mut url), (c"method", &mut method)] {
                l.get(i, key)?;
                if l.kind(-1) != NIL {
                    if l.kind(-1) != STRING {
                        return Err(format!("http.{} must be a string", key.to_string_lossy()));
                    }
                    if l.length(-1) > 0 {
                        *field = l.utf8(-1)?.to_owned()
                    }
                }
                l.pop(1)
            }
            l.get(i, c"body")?;
            if l.kind(-1) != NIL {
                if l.kind(-1) != STRING {
                    return Err("http.body must be a string".into());
                }
                body = l.string(-1).slice().to_vec();
            }
            l.pop(1);
        }
        let mut r = Self::new(
            Url::parse(&url).map_err(|_| "http URL must use HTTP(S) and include a host")?,
        );
        validate(&r.url)?;
        r.method = if name == "request" {
            method.to_ascii_uppercase()
        } else {
            name.to_ascii_uppercase()
        };
        if !token(&r.method) {
            return Err("http method must be an ASCII HTTP token".into());
        }
        r.body = body;
        if i == 0 {
            return Ok(r);
        }
        for (key, min, max) in [(c"timeout_ms", 1, 300000), (c"max_bytes", 0, 1 << 30)] {
            l.get(i, key)?;
            if l.kind(-1) != NIL {
                let n = l.integer(-1);
                if !l.is_integer(-1) || !(min..=max).contains(&n) {
                    return Err(format!(
                        "http.{} must be an integer from {min} to {max}",
                        key.to_string_lossy()
                    ));
                }
                if min == 1 {
                    r.timeout = Duration::from_millis(n as u64)
                } else {
                    r.limit = n as u64
                }
            }
            l.pop(1)
        }
        l.get(i, c"follow_redirects")?;
        if l.kind(-1) != NIL {
            if l.kind(-1) != BOOLEAN {
                return Err("http.follow_redirects must be a boolean".into());
            }
            r.follow = l.boolean(-1);
        }
        l.pop(1);
        for (key, header) in [(c"headers", true), (c"query", false)] {
            l.get(i, key)?;
            if l.kind(-1) != NIL {
                if l.kind(-1) != TABLE {
                    return Err(format!("http.{} must be a table", key.to_string_lossy()));
                }
                l.nil();
                while l.next(-2) {
                    if header {
                        if l.kind(-2) != STRING || l.kind(-1) != STRING {
                            return Err("http.headers must map strings to strings".into());
                        }
                        let (k, v) = (l.utf8(-2)?, l.utf8(-1)?);
                        if !token(k) || v.contains(['\r', '\n', '\0']) {
                            return Err(
                                "http header name is invalid or value contains a line break".into(),
                            );
                        }
                        r.headers.push((k.into(), v.into()))
                    } else {
                        if l.kind(-2) != STRING || !matches!(l.kind(-1), NUMBER | STRING | BOOLEAN)
                        {
                            return Err("http.query must map strings to scalar values".into());
                        }
                        let v = if l.kind(-1) == BOOLEAN {
                            l.boolean(-1).to_string()
                        } else {
                            l.utf8(-1)?.into()
                        };
                        let pair = url::form_urlencoded::Serializer::new(String::new())
                            .append_pair(l.utf8(-2)?, &v)
                            .finish()
                            .replace('+', "%20");
                        let query = match r.url.query() {
                            None => pair,
                            Some(q) => format!("{q}&{pair}"),
                        };
                        r.url.set_query(Some(&query))
                    }
                    l.pop(1);
                }
            }
            l.pop(1);
        }
        Ok(r)
    }
    pub fn perform(mut self, mut dest: impl Write) -> Result<Response> {
        let deadline = Instant::now() + self.timeout;
        for _ in 0..=10 {
            validate(&self.url)?;
            let remain = deadline.saturating_duration_since(Instant::now());
            if remain.as_millis() == 0 {
                return Err("HTTP request timed out".into());
            }
            let mut c = Easy::new();
            c.url(self.url.as_str()).map_err(failed)?;
            c.timeout(remain).map_err(failed)?;
            c.accept_encoding("").map_err(failed)?;
            if self.method == "HEAD" {
                c.nobody(true).map_err(failed)?;
            }
            if !self.body.is_empty() {
                c.post_fields_copy(&self.body).map_err(failed)?;
            }
            c.custom_request(&self.method).map_err(failed)?;
            let mut headers = List::new();
            for (name, value) in &self.headers {
                if !token(name) || value.contains(['\r', '\n', '\0']) {
                    return Err("http header name is invalid or value contains a line break".into());
                }
                headers
                    .append(&format!("{name}: {value}"))
                    .map_err(failed)?
            }
            c.http_headers(headers).map_err(failed)?;
            let mut response = Response {
                status: 0,
                reason: String::new(),
                url: self.url.clone(),
                headers: vec![],
            };
            let mut written = 0u64;
            let mut error = None;
            let redirect = std::cell::Cell::new(false);
            {
                let mut t = c.transfer();
                t.header_function(|data| {
                    let s = String::from_utf8_lossy(data);
                    let line = s.trim();
                    if line.starts_with("HTTP/") {
                        let mut parts = line.splitn(3, ' ');
                        parts.next();
                        let code = parts
                            .next()
                            .unwrap_or("")
                            .parse::<u32>()
                            .unwrap_or_default();
                        response.reason = parts.next().unwrap_or("").into();
                        response.headers.clear();
                        redirect.set(self.follow && matches!(code, 301 | 302 | 303 | 307 | 308))
                    } else if let Some((k, v)) = line.split_once(':') {
                        response.headers.push((k.into(), v.trim().into()))
                    }
                    true
                })
                .map_err(failed)?;
                t.write_function(|bytes| {
                    written = written.saturating_add(bytes.len() as u64);
                    if written > self.limit {
                        error = Some("HTTP response exceeds max_bytes".into());
                        return Ok(0);
                    }
                    if !redirect.get()
                        && let Err(e) = dest.write_all(bytes)
                    {
                        error = Some(e.to_string());
                        return Ok(0);
                    }
                    Ok(bytes.len())
                })
                .map_err(failed)?;
                let result = t.perform();
                drop(t);
                if let Some(e) = error {
                    return Err(e);
                }
                result.map_err(failed)?;
            }
            response.status = c.response_code().map_err(failed)?;
            if !redirect.get() {
                return Ok(response);
            }
            let location = response
                .headers
                .iter()
                .find(|(k, _)| k.eq_ignore_ascii_case("location"))
                .ok_or("Missing redirect location")?;
            let next = self.url.join(&location.1).map_err(|e| e.to_string())?;
            validate(&next)?;
            if self.url.scheme() == "https" && next.scheme() != "https" {
                return Err("Insecure redirect".into());
            }
            if self.url.origin() != next.origin() {
                self.headers.retain(|(k, _)| {
                    !matches!(
                        k.to_ascii_lowercase().as_str(),
                        "authorization" | "cookie" | "proxy-authorization" | "host"
                    )
                });
            }
            if response.status == 303
                || (self.method == "POST" && matches!(response.status, 301 | 302))
            {
                self.method = "GET".into();
                self.body.clear()
            }
            self.url = next;
        }
        Err("HTTP request failed: too many redirects".into())
    }
}

pub(super) fn call(l: &Stack<'_>, name: &str) -> Result<i32> {
    let mut body = vec![];
    let r = Request::parse(l, name)?.perform(&mut body)?;
    let mut headers = json!({});
    let mut raw = vec![];
    for (k, v) in r.headers {
        headers[k.to_ascii_lowercase()] = v.clone().into();
        raw.push(json!({"name":k,"value":v}))
    }
    l.push_json(&json!({"headers":headers,"raw_headers":raw,"ok":(200..300).contains(&r.status),"url":r.url.as_str(),"reason":r.reason}))?;
    l.push_integer(r.status.into());
    l.set(-2, c"status")?;
    l.push_bytes(&body);
    l.set(-2, c"body")?;
    Ok(1)
}
