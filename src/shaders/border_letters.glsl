// Compact five-by-seven capitals for tape and currency engraving. Bits are
// stored as two row groups so the same data works on GLSL, HLSL, and Metal.
uvec2 borderLetterBits(int letter) {
    if(letter==80)return uvec2(509487u,1057u);  // P
    if(letter==79)return uvec2(575022u,14897u); // O
    if(letter==76)return uvec2(33825u,31777u);  // L
    if(letter==73)return uvec2(135327u,31876u); // I
    if(letter==67)return uvec2(34350u,14881u);  // C
    if(letter==69)return uvec2(492607u,31777u); // E
    if(letter==68)return uvec2(575023u,15921u); // D
    if(letter==78)return uvec2(708209u,18233u); // N
    if(letter==84)return uvec2(135327u,4228u);  // T
    if(letter==82)return uvec2(509487u,17701u); // R
    if(letter==83)return uvec2(459838u,15888u); // S
    if(letter==36)return uvec2(464836u,4596u);  // $
    return uvec2(0u);
}
float borderLetterPixel(int letter,ivec2 cell) {
    if(cell.x<0 || cell.x>=5 || cell.y<0 || cell.y>=7)return 0.;
    uvec2 bits=borderLetterBits(letter);
    uint group=cell.y<4?bits.x:bits.y;
    int index=(cell.y%4)*5+cell.x;
    return float((group>>uint(index))&1u);
}
float borderLetter(vec2 p,int letter,float pixelSize) {
    ivec2 center=ivec2(floor(p));
    float distance=4.;
    for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x) {
        ivec2 cell=center+ivec2(x,y);
        if(borderLetterPixel(letter,cell)>.5) {
            vec2 q=abs(p-vec2(cell)-.5)-.5;
            distance=min(distance,length(max(q,vec2(0.)))+min(max(q.x,q.y),0.));
        }
    }
    return 1.-smoothstep(-.48/max(pixelSize,.35),.48/max(pixelSize,.35),distance);
}
int borderPoliceCharacter(int index) {
    // POLICE  /  DO NOT CROSS, with spacing between each repeated message.
    if(index==0)return 80;
    if(index==1)return 79;
    if(index==2)return 76;
    if(index==3)return 73;
    if(index==4)return 67;
    if(index==5)return 69;
    if(index==9)return 68;
    if(index==10)return 79;
    if(index==12)return 78;
    if(index==13)return 79;
    if(index==14)return 84;
    if(index==16)return 67;
    if(index==17)return 82;
    if(index==18)return 79;
    if(index==19 || index==20)return 83;
    return 32;
}
float borderPoliceText(float along,float across,float pixelSize) {
    float cycle=mod(along/pixelSize,23.*6.);
    int index=int(floor(cycle/6.));
    vec2 p=vec2(mod(cycle,6.),across/pixelSize+3.5);
    if(index==7) {
        // A diagonal separator stays vector sharp at every tape width.
        return borderStroke(p.x+(p.y-3.5)*.45-2.5,.55,.48/max(pixelSize,.35))
            *step(1.,p.y)*step(p.y,6.);
    }
    return borderLetter(p,borderPoliceCharacter(index),pixelSize);
}
