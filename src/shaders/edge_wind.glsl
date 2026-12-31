// A shared, seekable wind history for rising edge effects. Each episode has
// one signed gust and a quiet gap; unit timing retains the original cadence.
// Integrating a compact pulse over a packet's flight keeps its root fixed,
// while older gas retains the gust after fresh gas starts rising upright.
struct EdgeWind {
    vec3 progress;
    vec3 inverseDuration;
    vec3 impulse;
    vec3 integrated;
};

vec3 edgeWindIntegral(vec3 t) {
    t=clamp(t,0.,1.);
    return t*t*t*(10.+t*(-15.+t*6.));
}

EdgeWind edgeWind(float clock,float seed,float frequency,float durationScale) {
    if(frequency<=0. || durationScale<=0.)
        return EdgeWind(vec3(0.),vec3(0.),vec3(0.),vec3(0.));
    frequency=clamp(frequency,.05,4.);
    durationScale=clamp(durationScale,.05,4.);
    float period=5./frequency,episode=floor(clock/period);
    vec3 start=(.15+.35*vec3(backgroundHash(vec2(episode,11.),seed),
        backgroundHash(vec2(episode-1.,11.),seed),
        backgroundHash(vec2(episode-2.,11.),seed)))/frequency;
    vec3 duration=(2.+.4*vec3(backgroundHash(vec2(episode,29.),seed),
        backgroundHash(vec2(episode-1.,29.),seed),
        backgroundHash(vec2(episode-2.,29.),seed)))*durationScale;
    // Prevent opposing gusts from overlapping or exceeding the existing
    // displacement/sample bounds. Very long gusts fill most of their interval.
    duration=min(duration,vec3(period*.85));
    vec3 direction=step(.5,vec3(backgroundHash(vec2(episode,47.),seed),
        backgroundHash(vec2(episode-1.,47.),seed),
        backgroundHash(vec2(episode-2.,47.),seed)))*2.-1.;
    vec3 strength=.8+.2*vec3(backgroundHash(vec2(episode,71.),seed),
        backgroundHash(vec2(episode-1.,71.),seed),
        backgroundHash(vec2(episode-2.,71.),seed));
    vec3 inverseDuration=1./duration;
    float localClock=clock-episode*period;
    // At 4x cadence the period is 1.25 clock units. The oldest smoke packet
    // remembers 1.75 units, requiring the current and two previous episodes.
    vec3 progress=(vec3(localClock,localClock+period,localClock+2.*period)-start)*inverseDuration;
    // The derivative of smootherstep peaks at 15/8. This normalization
    // makes the velocity pulse 16*t*t*(1-t)*(1-t), bounded by one.
    return EdgeWind(progress,inverseDuration,
        direction*strength*duration*(8./15.),edgeWindIntegral(progress));
}

float edgeWindTravel(EdgeWind wind,float history) {
    vec3 earlier=edgeWindIntegral(wind.progress-history*wind.inverseDuration);
    return dot(wind.impulse,max(wind.integrated-earlier,vec3(0.)));
}

float edgeWindPeak(EdgeWind wind,float history) {
    // The pulse is unimodal, so its exact maximum on a history interval is
    // at the midpoint or its nearest endpoint. Episodes never overlap.
    vec3 t=clamp(clamp(vec3(.5),wind.progress-history*wind.inverseDuration,
        wind.progress),0.,1.);
    vec3 pulse=16.*t*t*(1.-t)*(1.-t);
    vec3 maximum=abs(wind.impulse)*wind.inverseDuration*(15./8.)*pulse;
    return max(maximum.x,max(maximum.y,maximum.z));
}
