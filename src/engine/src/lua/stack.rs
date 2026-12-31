//! The Lua state is thread-confined. All operations that can call user code
//! run through pcall, including indexing tables with metatables. Lua owns the
//! stack and strings. Rust objects live in a typed registry until collection.
/// Lua strings may contain arbitrary binary data. Decode UTF-8 only for textual fields.
#[derive(Debug, Clone, Copy, Default)]
pub(super) struct Text<'a>(&'a [u8]);
impl<'a> From<&'a str> for Text<'a> {
    fn from(value: &'a str) -> Self {
        Self(value.as_bytes())
    }
}
impl<'a> From<&'a [u8]> for Text<'a> {
    fn from(value: &'a [u8]) -> Self {
        Self(value)
    }
}
impl<'a> Text<'a> {
    pub fn slice(self) -> &'a [u8] {
        self.0
    }
    pub fn text(self) -> &'a str {
        std::str::from_utf8(self.0).unwrap_or_default()
    }
}
use mlua_sys::*;
use std::{any::Any, cell::RefCell, collections::HashMap, ffi::CStr, marker::PhantomData, rc::Rc};

pub(super) type State = *mut lua_State;
pub(super) type Result<T> = std::result::Result<T, String>;
pub(super) const NIL: i32 = LUA_TNIL;
pub(super) const BOOLEAN: i32 = LUA_TBOOLEAN;
pub(super) const NUMBER: i32 = LUA_TNUMBER;
pub(super) const STRING: i32 = LUA_TSTRING;
pub(super) const TABLE: i32 = LUA_TTABLE;
pub(super) const FUNCTION: i32 = LUA_TFUNCTION;
pub(super) const USERDATA: i32 = LUA_TUSERDATA;

#[derive(Clone, Copy)]
pub(super) struct Knot {
    pub time: f64,
    pub target: [f64; 2],
    pub followed: [f64; 2],
}

pub(super) struct Stack<'lua> {
    pub state: State,
    _lifetime: PhantomData<&'lua lua_State>,
}

struct Entry {
    owner: usize,
    value: Rc<dyn Any>,
}
// Index by the identity of the Lua allocation, not a pointer stored in
// userdata. Even debug.setmetatable cannot forge a Rust value or destructor.
thread_local! {
    static OBJECTS:RefCell<HashMap<usize,Entry>> = RefCell::new(HashMap::new());
}
unsafe extern "C-unwind" fn collect(s: State) -> i32 {
    unsafe {
        if lua_type(s, 1) == USERDATA {
            let key = lua_topointer(s, 1) as usize;
            OBJECTS.with_borrow_mut(|m| m.remove(&key));
        }
    }
    0
}

unsafe extern "C-unwind" fn budget(s: State, _: *mut lua_Debug) {
    unsafe {
        luaL_error(s, c"Lua instruction budget exceeded".as_ptr());
    }
}
unsafe extern "C-unwind" fn get(s: State) -> i32 {
    unsafe {
        lua_gettable(s, 1);
    }
    1
}
unsafe extern "C-unwind" fn set(s: State) -> i32 {
    unsafe {
        lua_settable(s, 1);
    }
    0
}
unsafe extern "C-unwind" fn count(s: State) -> i32 {
    unsafe {
        lua_pushinteger(s, luaL_len(s, 1));
    }
    1
}

unsafe extern "C-unwind" fn invoke(s: State) -> i32 {
    // Drop every Rust owner before lua_error transfers control to Lua.
    let l = Stack {
        state: s,
        _lifetime: PhantomData,
    };
    let result = std::panic::catch_unwind(|| {
        let id = l.integer(lua_upvalueindex(1)) as i32;
        if !l.check(40) {
            return Err("Lua helper exceeded available stack space".into());
        }
        if id < 0 {
            super::native::dispatch(&l, (-1i64 - i64::from(id)) as usize)
        } else {
            super::helpers::invoke(&l, id)
        }
    });
    match result {
        Ok(Ok(n)) => return n,
        Ok(Err(e)) => l.push_string(&e),
        Err(_) => l.push_string("Internal Lua helper error"),
    }
    unsafe { luaL_error(s, c"%s".as_ptr(), lua_tostring(s, -1)) }
}

impl Stack<'static> {
    pub fn new() -> Result<Self> {
        let state = unsafe { luaL_newstate() };
        if state.is_null() {
            return Err("Cannot allocate Lua runtime".into());
        }
        unsafe {
            luaL_openlibs(state);
        }
        Ok(Self {
            state,
            _lifetime: PhantomData,
        })
    }
    pub fn close(&mut self) {
        let owner = self.owner();
        unsafe { lua_close(self.state) }
        OBJECTS.with_borrow_mut(|m| m.retain(|_, e| e.owner != owner));
    }
}
impl Stack<'_> {
    fn owner(&self) -> usize {
        unsafe { lua_topointer(self.state, LUA_REGISTRYINDEX) as usize }
    }
    pub fn user<T: Any>(&self, index: i32) -> Option<Rc<T>> {
        if self.kind(index) != USERDATA {
            return None;
        }
        let key = unsafe { lua_topointer(self.state, index) } as usize;
        OBJECTS.with_borrow(|map| map.get(&key)?.value.clone().downcast().ok())
    }
    // The methods table is on top. Lua owns only an opaque token. Closures
    // retain user values (colors, seeds, etc.) in the GC-visible Lua graph.
    pub fn methods(&self, name: &CStr) -> bool {
        self.raw(LUA_REGISTRYINDEX, name);
        if self.kind(-1) == TABLE {
            return true;
        }
        self.pop(1);
        self.table();
        false
    }
    pub fn push_user<T: Any>(&self, name: &CStr, value: T, refs: &[i32]) {
        let s = self.state;
        let methods = self.top();
        unsafe {
            let key = lua_newuserdatauv(s, 1, refs.len() as i32) as usize;
            if luaL_newmetatable(s, name.as_ptr()) != 0 {
                lua_pushstring(s, name.as_ptr());
                lua_setfield(s, -2, c"__metatable".as_ptr());
                lua_pushcfunction(s, collect);
                lua_setfield(s, -2, c"__gc".as_ptr());
                lua_pushvalue(s, methods);
                lua_setfield(s, -2, c"__index".as_ptr());
            }
            lua_setmetatable(s, -2);
            for (i, &r) in refs.iter().enumerate() {
                lua_pushvalue(s, r);
                lua_setiuservalue(s, -2, i as i32 + 1);
            }
            let entry = Entry {
                owner: self.owner(),
                value: Rc::new(value),
            };
            OBJECTS.with_borrow_mut(|m| m.insert(key, entry));
            lua_remove(s, methods);
        }
    }
    pub fn user_value(&self, n: i32) {
        unsafe {
            lua_getiuservalue(self.state, 1, n);
        }
    }
    pub fn top(&self) -> i32 {
        unsafe { lua_gettop(self.state) }
    }
    pub fn truncate(&self, n: i32) {
        unsafe { lua_settop(self.state, n) }
    }
    pub fn pop(&self, n: i32) {
        self.truncate(-n - 1)
    }
    pub fn kind(&self, i: i32) -> i32 {
        unsafe { lua_type(self.state, i) }
    }
    pub fn check(&self, n: i32) -> bool {
        unsafe { lua_checkstack(self.state, n) != 0 }
    }
    pub fn absolute(&self, i: i32) -> i32 {
        unsafe { lua_absindex(self.state, i) }
    }
    pub fn boolean(&self, i: i32) -> bool {
        unsafe { lua_toboolean(self.state, i) != 0 }
    }
    pub fn number(&self, i: i32) -> f64 {
        unsafe { lua_tonumber(self.state, i) }
    }
    pub fn is_integer(&self, i: i32) -> bool {
        unsafe { lua_isinteger(self.state, i) != 0 }
    }
    pub fn integer(&self, i: i32) -> i64 {
        unsafe {
            if lua_isinteger(self.state, i) != 0 {
                lua_tointeger(self.state, i)
            } else {
                0
            }
        }
    }
    pub fn length(&self, i: i32) -> usize {
        unsafe { lua_rawlen(self.state, i) }
    }
    pub fn next(&self, i: i32) -> bool {
        unsafe { lua_next(self.state, i) != 0 }
    }
    pub fn at(&self, i: i32, n: i64) {
        unsafe {
            lua_rawgeti(self.state, i, n);
        }
    }
    pub fn raw(&self, i: i32, key: &CStr) {
        let i = self.absolute(i);
        unsafe {
            lua_pushstring(self.state, key.as_ptr());
            lua_rawget(self.state, i);
        }
    }
    pub fn duplicate(&self, i: i32) {
        unsafe { lua_pushvalue(self.state, i) }
    }
    pub fn nil(&self) {
        unsafe { lua_pushnil(self.state) }
    }
    pub fn table(&self) {
        unsafe { lua_createtable(self.state, 0, 0) }
    }
    pub fn push_integer(&self, v: i64) {
        unsafe { lua_pushinteger(self.state, v) }
    }
    pub fn push_number(&self, v: f64) {
        unsafe { lua_pushnumber(self.state, v) }
    }
    pub fn push_bytes(&self, v: &[u8]) {
        unsafe {
            lua_pushlstring(self.state, v.as_ptr().cast(), v.len());
        }
    }
    pub fn push_string(&self, v: &str) {
        self.push_bytes(v.as_bytes())
    }
    pub fn budget(&self) {
        unsafe {
            lua_sethook(self.state, Some(budget), LUA_MASKCOUNT, 10_000_000);
        }
    }
    pub fn global(&self, key: &CStr) {
        unsafe {
            lua_pushglobaltable(self.state);
        }
        self.raw(-1, key);
        self.remove(-2)
    }
    pub fn publish(&self, key: &CStr) {
        unsafe {
            lua_pushglobaltable(self.state);
            lua_pushstring(self.state, key.as_ptr())
        };
        self.duplicate(-3);
        self.cache(-3);
        self.pop(2)
    }
    pub fn registry(&self, key: &CStr) {
        unsafe {
            lua_setfield(self.state, LUA_REGISTRYINDEX, key.as_ptr());
        }
    }
    fn simple(&self, index: i32) -> bool {
        if self.kind(index) != TABLE {
            return false;
        }
        if unsafe { lua_getmetatable(self.state, index) } == 0 {
            return true;
        }
        self.pop(1);
        false
    }
    pub fn get(&self, index: i32, key: &CStr) -> Result<()> {
        if self.simple(index) {
            self.raw(index, key);
            return Ok(());
        }
        let index = self.absolute(index);
        unsafe {
            lua_pushcfunction(self.state, get);
            self.duplicate(index);
            lua_pushstring(self.state, key.as_ptr());
        }
        self.call(2, 1)
    }
    pub fn set(&self, index: i32, key: &CStr) -> Result<()> {
        if self.simple(index) {
            unsafe {
                lua_setfield(self.state, index, key.as_ptr());
            }
            return Ok(());
        }
        let index = self.absolute(index);
        unsafe {
            lua_pushcfunction(self.state, set);
            self.duplicate(index);
            lua_pushstring(self.state, key.as_ptr());
        }
        self.duplicate(-4);
        self.call(3, 0)?;
        self.pop(1);
        Ok(())
    }
    // Only read while the Lua value is rooted on the stack.
    pub fn string(&self, index: i32) -> Text<'_> {
        let mut len = 0;
        let ptr = unsafe { lua_tolstring(self.state, index, &mut len) };
        if ptr.is_null() {
            return Text::default();
        }
        unsafe { std::slice::from_raw_parts(ptr.cast(), len) }.into()
    }
    pub fn status(&self, code: i32) -> Result<()> {
        if code == 0 {
            Ok(())
        } else if matches!(self.kind(-1), STRING | NUMBER) {
            Err(String::from_utf8_lossy(self.string(-1).slice()).into_owned())
        } else {
            Err("Lua callback raised a non-string error".into())
        }
    }
    pub fn load(&self, name: &CStr, src: &[u8]) -> Result<()> {
        self.status(unsafe {
            luaL_loadbuffer(self.state, src.as_ptr().cast(), src.len(), name.as_ptr())
        })
    }
    pub fn file(&self, path: &std::path::Path) -> Result<()> {
        // Read with native paths, including UTF-16 Windows paths. Reproduce
        // luaL_loadfile's optional BOM and shebang handling and keep line
        // numbers and @filename chunk names intact for diagnostics.
        let name = std::ffi::CString::new(format!("@{}", path.display()))
            .map_err(|_| "Invalid composition path")?;
        let data =
            std::fs::read(path).map_err(|err| format!("cannot open {}: {err}", path.display()))?;
        let mut src = data.strip_prefix(b"\xef\xbb\xbf").unwrap_or(&data);
        if src.starts_with(b"#") {
            src = src
                .iter()
                .position(|&b| b == b'\n')
                .map_or(&[][..], |i| &src[i..]);
            if src.starts_with(b"\n\x1bLua") {
                src = &src[1..]
            }
        }
        self.load(&name, src)
    }
    pub fn call(&self, n: i32, m: i32) -> Result<()> {
        self.status(unsafe { lua_pcall(self.state, n, m, 0) })
    }
    pub fn install(&self, (name, src): (&CStr, &[u8])) -> Result<()> {
        self.load(name, src)?;
        self.call(0, 1)?;
        self.global(c"Layercake");
        self.call(1, 0)
    }
    pub fn push_bool(&self, b: bool) {
        unsafe { lua_pushboolean(self.state, b.into()) }
    }
    pub fn closure(&self, id: i32, captures: i32) {
        self.push_integer(id.into());
        unsafe {
            lua_insert(self.state, -captures - 1);
            lua_pushcclosure(self.state, invoke, captures + 1)
        }
    }
    pub fn up(&self, i: i32) -> i32 {
        lua_upvalueindex(i + 1)
    }
    pub fn metatable(&self, i: i32) {
        unsafe {
            lua_setmetatable(self.state, i);
        }
    }
    pub fn numeric(&self, i: i32) -> Result<f64> {
        let mut ok = 0;
        let v = unsafe { lua_tonumberx(self.state, i, &mut ok) };
        (ok != 0)
            .then_some(v)
            .ok_or_else(|| format!("bad argument #{i} (number expected)"))
    }
    pub fn whole(&self, i: i32) -> Result<i64> {
        let mut ok = 0;
        let v = unsafe { lua_tointegerx(self.state, i, &mut ok) };
        (ok != 0)
            .then_some(v)
            .ok_or_else(|| format!("bad argument #{i} (integer expected)"))
    }
    pub fn store(&self, i: i32, n: i64) {
        unsafe { lua_rawseti(self.state, i, n) }
    }
    pub fn indexed(&self, i: i32, n: i64) -> Result<()> {
        let index = self.absolute(i);
        unsafe {
            lua_pushcfunction(self.state, get);
        }
        self.duplicate(index);
        self.push_integer(n);
        self.call(2, 1)
    }
    pub fn count(&self, i: i32) -> Result<i64> {
        let index = self.absolute(i);
        unsafe {
            lua_pushcfunction(self.state, count);
        }
        self.duplicate(index);
        self.call(1, 1)?;
        let n = self.integer(-1);
        self.pop(1);
        Ok(n)
    }
    pub fn cache(&self, i: i32) {
        unsafe { lua_rawset(self.state, i) }
    }
    pub fn lookup(&self, i: i32) {
        unsafe {
            lua_rawget(self.state, i);
        }
    }
    pub fn remove(&self, i: i32) {
        unsafe { lua_remove(self.state, i) }
    }
    pub fn push_follow(&self, keys: &[Knot], half_life: f64, point: bool, sample: i32) {
        self.table();
        self.closure(sample, 0);
        unsafe { lua_setfield(self.state, -2, c"sample".as_ptr()) };
        self.push_user(
            c"Layercake.Follow",
            (Rc::<[Knot]>::from(keys), half_life, point),
            &[],
        );
    }
    pub fn follow(&self) -> Result<(Rc<[Knot]>, f64, bool)> {
        self.user::<(Rc<[Knot]>, f64, bool)>(1)
            .map(|v| (*v).clone())
            .ok_or_else(|| "expected a follow track".into())
    }
}
