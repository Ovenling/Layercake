//! Native Lua callbacks backed by Rust. Capture a checked method index
//! instead of a raw function pointer in the Lua-accessible upvalues.
use super::stack::*;
use std::ffi::CStr;
mod animation;
mod annotation;
mod authoring;
mod curves;
mod layout;
mod math;
mod motion;
mod noise;
mod numbers;
mod particle_presets;
mod particles;
mod text;

macro_rules! methods {
    ($($module:ident => [$($name:ident),+]),+ $(,)?) => {
        #[derive(Clone,Copy,PartialEq,Eq)]
        #[repr(i32)]
        enum Op { $($($name,)+)+ }
        const OPS:&[Op]=&[$($(Op::$name,)+)+];
        fn dispatch(l:&Stack<'_>,op:Op)->Result<i32>{
            match op{$($(Op::$name)|+ =>$module::call(l,op),)+}
        }
    }
}
methods! {
    animation=>[Follow,Sample,Entrance,Exit,Fade,Slide,Wipe,Crossfade,AssetClock],
    motion=>[Motion],
    layout=>[Grid,Linear,Align,Distribute],
    authoring=>[Anchor,Fit,Timeline,Cue],
    particles=>[Emitter,Particles,Size,Capacity],
    particle_presets=>[Preset],
    curves=>[Curve,Bezier,CubicBezier,Css],
    math=>[Clamp,Lerp,Progress,Between,Ease,Tween,Stagger,MapRange,Interpolate,Spring,Seconds,Frames,Random,
        Repeat,PingPong,Oscillate,Pulse,Expo,ExpIn,Cubic,Quart,ScalarSpring,Snap,Soft,Decay,F32,Multiply,Add,
        Hash,Fract,Beat,Frame,Kde],
    noise=>[Noise,Shake],
    text=>[Reveal,Typewriter,Blink],
    annotation=>[HandDrawn],
    numbers=>[Format,Counter,Truthy,Slice],
}
pub(super) fn invoke(l: &Stack<'_>, id: i32) -> Result<i32> {
    let &op = OPS.get(id as usize).ok_or("Unknown Layercake helper")?;
    dispatch(l, op)
}
impl Stack<'_> {
    fn bind(&self, name: &CStr, op: Op, root: bool) -> Result<()> {
        if root {
            self.duplicate(-1)
        }
        self.closure(op as i32, i32::from(root));
        self.set(-2, name)
    }
    pub(super) fn absent(&self, i: i32) -> bool {
        self.kind(i) <= NIL
    }
    fn false_or_nil(&self, i: i32) -> bool {
        self.absent(i) || (self.kind(i) == BOOLEAN && !self.boolean(i))
    }
    pub(super) fn required_table(&self, i: i32) -> Result<()> {
        if self.kind(i) == TABLE {
            Ok(())
        } else {
            Err(format!("bad argument #{i} (table expected)"))
        }
    }
    pub(super) fn options(&self, i: i32) -> Result<()> {
        if self.absent(i) {
            self.truncate(i - 1);
            self.table();
            Ok(())
        } else {
            self.required_table(i)
        }
    }
    fn finite(&self, i: i32) -> Result<f64> {
        if self.kind(i) != NUMBER {
            return Err("helper values must be numbers".into());
        }
        let v = self.number(i);
        if v.is_finite() {
            Ok(v)
        } else {
            Err("helper values must be finite".into())
        }
    }
    fn option(&self, key: &CStr, default: f64) -> Result<f64> {
        self.get(2, key)?;
        let n = if self.absent(-1) {
            default
        } else {
            self.finite(-1)?
        };
        self.pop(1);
        Ok(n)
    }
    fn flag(&self, key: &CStr, default: bool) -> Result<bool> {
        self.get(2, key)?;
        let b = match self.kind(-1) {
            NIL => default,
            BOOLEAN => self.boolean(-1),
            _ => return Err("boolean expected".into()),
        };
        self.pop(1);
        Ok(b)
    }
    fn text_option(&self, key: &CStr, default: &str) -> Result<String> {
        self.get(2, key)?;
        let text = match self.kind(-1) {
            NIL => default.to_owned(),
            STRING => String::from_utf8_lossy(self.string(-1).slice()).into_owned(),
            _ => return Err("string expected".into()),
        };
        self.pop(1);
        Ok(text)
    }
    fn put(&self, key: &CStr, n: f64) -> Result<()> {
        self.push_number(n);
        self.set(-2, key)
    }
    fn result(&self, value: f64) -> Result<i32> {
        self.push_number(value);
        Ok(1)
    }
}
pub(super) fn install(l: &Stack<'_>) -> Result<()> {
    use Op::*;
    curves::install(l)?;
    l.table();
    for (name, op) in [
        (c"grid", Grid),
        (c"stack", Linear),
        (c"align", Align),
        (c"distribute", Distribute),
    ] {
        l.bind(name, op, false)?;
    }
    l.set(-2, c"layout")?;
    l.bind(c"_animation_clock", AssetClock, false)?;
    l.bind(c"_hand_drawn", HandDrawn, false)?;
    for (name, op) in [(c"anchor", Anchor), (c"fit", Fit), (c"timeline", Timeline)] {
        l.bind(name, op, false)?;
    }
    for (name, op) in [
        (c"follow", Follow),
        (c"entrance", Entrance),
        (c"exit", Exit),
        (c"fade", Fade),
        (c"slide", Slide),
        (c"wipe", Wipe),
        (c"crossfade", Crossfade),
        (c"_sample_motion", Motion),
        (c"particle_emitter", Emitter),
        (c"_sample_preset", Preset),
        (c"clamp", Clamp),
        (c"lerp", Lerp),
        (c"progress", Progress),
        (c"between", Between),
        (c"ease", Ease),
        (c"tween", Tween),
        (c"stagger", Stagger),
        (c"map_range", MapRange),
        (c"interpolate", Interpolate),
        (c"spring", Spring),
        (c"seconds", Seconds),
        (c"frames", Frames),
        (c"random", Random),
        (c"repeat_progress", Repeat),
        (c"ping_pong", PingPong),
        (c"oscillate", Oscillate),
        (c"pulse", Pulse),
        (c"_gaussian_kde", Kde),
        (c"noise", Noise),
        (c"shake", Shake),
        (c"truthy", Truthy),
        (c"slice", Slice),
        (c"format_number", Format),
        (c"counter", Counter),
        (c"text_reveal", Reveal),
        (c"typewriter", Typewriter),
        (c"cursor_blink", Blink),
    ] {
        l.bind(name, op, true)?;
    }
    l.get(-1, c"lerp")?;
    l.set(-2, c"mix")?;
    l.global(c"math");
    for (name, alias) in [
        (c"clamp", c"clamp"),
        (c"lerp", c"lerp"),
        (c"progress", c"prog"),
    ] {
        l.get(-2, name)?;
        l.set(-2, alias)?;
    }
    for (name, op) in [
        (c"expo", Expo),
        (c"expin", ExpIn),
        (c"cubic", Cubic),
        (c"quart", Quart),
        (c"spring", ScalarSpring),
        (c"snap", Snap),
        (c"soft", Soft),
        (c"pulse", Decay),
        (c"f32", F32),
        (c"mul", Multiply),
        (c"add", Add),
        (c"hash", Hash),
        (c"fract", Fract),
        (c"beat", Beat),
        (c"frame", Frame),
    ] {
        l.bind(name, op, false)?;
    }
    l.pop(1);
    Ok(())
}
