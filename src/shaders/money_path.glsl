// Periodic cubic trajectory through fixed arc-length knots. Using the same
// curve's analytic tangent avoids following raster-cell direction changes.
vec4 moneyPose(PrintContour contour,float target,float size) {
    float knots=max(8.,floor(contour.perimeter/clamp(size*.5,6.,16.)+.5));
    float spacing=contour.perimeter/knots;
    float parameter=mod(target,contour.perimeter)/spacing;
    float knot=floor(parameter),t=parameter-knot;
    vec2 points[4];PrintContour unused;
    for(int i=0;i<4;++i)
        points[i]=contourPosition(contour,(knot+float(i)-1.)*spacing,unused);
    float t2=t*t,t3=t2*t,back=1.-t;
    vec2 anchor=(points[0]*back*back*back+points[1]*(3.*t3-6.*t2+4.)+
        points[2]*(-3.*t3+3.*t2+3.*t+1.)+points[3]*t3)/6.;
    vec2 tangent=(points[1]-points[0])*(.5*back*back)+
        (points[2]-points[1])*(.5+t-t2)+(points[3]-points[2])*(.5*t2);
    return vec4(anchor,normalize(tangent+vec2(1e-10,0.)));
}
