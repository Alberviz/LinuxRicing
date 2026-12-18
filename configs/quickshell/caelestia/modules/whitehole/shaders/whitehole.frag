#version 440
// Fuente de verdad: olimpo/app/src/warp/shaders.ts (AE1_BLANCO) y docs/WARP.md
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;
    vec2  size;
    float rad;
    float upx;
    float en;
    float vis;
    float pulse;
    float spin;
    float pull;
    float tsec;
    float closing;
    vec2  quadPos;
    vec2  scrSize;
    float lente;
    float fuerza;
};
layout(binding = 1) uniform sampler2D bg;

#define R rad
#define U upx
#define T tsec

const float estrellas = 1.0;
const float reposo = 0.0;
const float discoReposo = 0.0;
const float TILT = -0.29670597;
const float RIN = 3.0;
const float ROUT = 10.5;
const float LENTE_TE = 1.38;
const float LENTE_RMAX = 5.8;

float sm(float a, float b, float x){ float t = clamp((x - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
float h11(float n){ return fract(sin(n * 127.1) * 43758.5453); }
float h21(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p){
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float bordes(vec2 p){ vec2 m = size * 0.5 - abs(p); return sm(0.0, 36.0 * U, min(m.x, m.y)); }
float trama(){ return (h21(gl_FragCoord.xy + fract(T) * 61.0) - 0.5) / 160.0; }

float sparks(vec2 s, float t, float n, float spread, float speed, float cone){
    float acc = 0.0;
    float ang = atan(s.x, s.y);
    for (int i = 0; i < 3; i++){
        float fi = float(i);
        float b = floor((ang + 3.14159265) / 6.2831853 * n);
        float h = h11(b * 1.37 + fi * 11.3);
        float life = fract(t * speed * (0.55 + 0.9 * h) + h * 5.0 + fi * 0.37);
        float pa = ((b + 0.5 + (h11(b * 3.1 + fi) - 0.5) * 0.7) / n) * 6.2831853 - 3.14159265;
        float bend = 0.35 * life * sign(pa + 0.0001);
        float pr = 1.05 + pow(life, 0.8) * spread;
        vec2 pp = pr * vec2(sin(pa + bend * 0.3), cos(pa + bend * 0.3));
        float d = length(s - pp);
        float sz = 0.045 + 0.04 * h;
        float c = exp(-pow(pa / cone, 2.0));
        acc += exp(-d * d / (sz * sz)) * (1.0 - life) * sm(0.0, 0.08, life) * c;
    }
    return acc;
}

vec3 paleta(float t){ return mix(vec3(1.0, 1.0, 1.0), vec3(0.42, 0.6, 1.0), pow(t, 0.8)); }

vec3 cielo(vec2 p, float b, float sg, float giro){
    float rp = length(p);
    if (estrellas < 0.001 || rp > R * 9.0 || rp < 1.0) return vec3(0.0);
    vec2 L = p - sg * p * b * b / (rp * rp);
    float an = giro * R * R / (rp * rp + R * R);
    float c = cos(an), s = sin(an);
    L = vec2(L.x * c - L.y * s, L.x * s + L.y * c);
    vec2 g = L / (16.0 * U);
    vec2 i = floor(g), f = fract(g) - 0.5;
    float h = h21(i);
    if (h < 0.72) return vec3(0.0);
    vec2 o = (vec2(h21(i + 3.1), h21(i + 7.7)) - 0.5) * 0.6;
    float d = length(f - o);
    float tw = 0.7 + 0.3 * sin(T * 1.7 + h * 60.0);
    float mag = 1.0 + 1.6 * sm(2.4, 1.1, rp / R);
    return mix(vec3(0.72, 0.8, 1.0), vec3(1.0, 0.88, 0.74), h21(i + 1.3))
        * smoothstep((0.07 + 0.1 * h21(i + 5.5)) * mag, 0.0, d)
        * tw * (h - 0.72) * 2.2 * mag * sm(9.0, 4.0, rp / R) * sm(1.08, 1.5, rp / R) * estrellas;
}

float gas(vec3 x, float rc, float dir, float flujo){
    float w = pow(rc / RIN, -1.5);
    float a = atan(x.z, x.x) - dir * spin * 2.2 * w;
    vec2 e = vec2(cos(a), sin(a));
    float g = vn(e * 4.0 + vec2(rc * 1.9 + flujo, 0.0)) * 0.6 + vn(e * 11.0 + vec2(0.0, rc * 4.3 + flujo * 2.0)) * 0.4;
    return 0.3 + 1.4 * smoothstep(0.3, 0.78, g);
}

vec4 trazar(vec2 s, float dir, float flujo, float brillo, out float tr){
    float c = cos(TILT), sn = sin(TILT);
    vec2 q = vec2(s.x * c + s.y * sn, -s.x * sn + s.y * c) * 2.598;
    vec3 f = normalize(vec3(0.0, -0.170, 1.0)), up = normalize(cross(f, vec3(1.0, 0.0, 0.0)));
    vec3 pos = vec3(q.x, 0.0, 0.0) - up * q.y - f * 14.0;
    vec3 vel = f;
    vec3 hv = cross(pos, vel);
    float h2 = dot(hv, hv);
    vec3 col = vec3(0.0);
    tr = 1.0;
    float cap = 0.0;
    for (int i = 0; i < 56; i++){
        float rr = length(pos);
        if (rr < 1.03){ cap = 1.0; break; }
        float dt = clamp(0.13 * rr, 0.04, 1.5);
        vel += -1.5 * h2 * pos / pow(rr, 5.0) * dt;
        vec3 np = pos + vel * dt;
        if (pos.y * np.y < 0.0){
            vec3 x = mix(pos, np, pos.y / (pos.y - np.y));
            float rc = length(x.xz);
            if (rc > RIN && rc < ROUT){
                float rn = (rc - RIN) / (ROUT - RIN);
                float edge = sm(RIN, RIN + 0.7, rc) * (1.0 - sm(ROUT - 4.0, ROUT, rc));
                vec3 tg = normalize(vec3(-x.z, 0.0, x.x)) * dir;
                float be = sqrt(0.5 / rc);
                float D = sqrt(1.0 - be * be) / (1.0 - be * dot(tg, -normalize(vel)));
                float I = pow(RIN / rc, 1.5) * pow(D, 3.0) * gas(x, rc, dir, flujo) * edge;
                I += pulse * 1.4 * exp(-pow((rc - RIN - 0.6) / 0.8, 2.0)) * pow(D, 3.0);
                col += tr * paleta(clamp(rn * 1.15 - (D - 1.0) * 0.6, 0.0, 1.0)) * I * brillo;
                tr *= 1.0 - 0.8 * edge * clamp(I * 1.2, 0.0, 1.0);
            }
        }
        pos = np;
        if (rr > 18.0 && dot(pos, vel) > 0.0) break;
    }
    return vec4(col, cap);
}

float desvio(float s){
    float c = LENTE_TE / -log(1.0 - 1.0 / LENTE_TE);
    return -c * log(1.0 - 1.0 / max(s, 1.004)) * (1.0 - sm(LENTE_TE, LENTE_RMAX, s));
}

float empujePulso(float s, float rw){
    return pulse * 0.34 * exp(-pow((s - rw) / 0.55, 2.0)) * sm(1.0, 1.3, s) * (1.0 - sm(5.4, 6.6, s));
}

vec3 muestra(vec2 q){
    vec2 uv = (quadPos + size * 0.5 + q) / scrSize;
    return texture(bg, clamp(1.0 - abs(1.0 - abs(uv)), 0.0, 1.0)).rgb;
}

void main(){
    vec2 p = (qt_TexCoord0 - 0.5) * size;
    float g = 1.0 + 0.09 * sin(3.14159 * pulse);
    vec2 s = p / (R * g);
    float r = length(s);
    if (r > 9.0){ fragColor = vec4(0.0); return; }
    float b = bordes(p);
    float tr = 1.0;
    vec4 d = vec4(0.0);
    if (r < 4.6) d = trazar(s, -1.0, -T * 0.45 - pull * 1.2, vis * (0.5 + 0.8 * en), tr);
    vec3 rgb = d.rgb;
    float a = 0.0;
    vec3 cap = vec3(0.0);
    if (lente > 0.001){
        float Rg = R * g;
        float kv = min(vis, 1.0);
        float rw = 1.08 + (1.0 - pulse) * 5.5;
        float dl = (desvio(r) + empujePulso(r, rw)) * kv;
        float b0 = r - dl;
        float r1 = r + 1.0 / max(Rg, 1.0);
        float b1 = r1 - (desvio(r1) + empujePulso(r1, rw)) * kv;
        float huella = clamp(abs(b1 - b0) * Rg, 1.0, 14.0) - 1.0;
        vec2 dir = s / max(r, 0.001);
        for (int i = 0; i < 5; i++) cap += muestra(dir * (b0 * Rg + (float(i) - 2.0) * 0.25 * huella));
        cap *= 0.2;
        float cerca = exp(-max(r - 1.0, 0.0) * 1.45) * kv;
        float anillo = exp(-pow((r - LENTE_TE) / 0.22, 2.0)) * kv;
        float lum = dot(cap, vec3(0.2126, 0.7152, 0.0722));
        vec3 shift = mix(vec3(1.0), vec3(0.72, 0.94, 1.40), clamp(cerca * 0.85 + anillo * 0.25, 0.0, 1.0));
        cap = cap * shift * (1.0 + cerca * (0.48 + 0.32 * pulse) + anillo * 0.16)
            + vec3(0.18, 0.38, 0.70) * lum * (cerca * 0.52 + anillo * 0.15);
        a = lente * sm(0.5, 3.0, abs(dl) * Rg) * b;
    }
    vec3 fondo = cielo(p, 1.5 * R, -1.0, -1.0 - 3.0 * pulse) * vis * 0.8 * (1.0 - a);
    rgb += (1.0 - d.a) * tr * (vec3(0.6, 0.74, 1.0) * vis * ((0.12 + 0.1 * en) * exp(-max(r - 0.9, 0.0) * 0.9) + 0.06 * exp(-max(r - 1.0, 0.0) * 0.3) * sm(9.0, 5.0, r)) + fondo);
    if (pulse > 0.0){
        float k = 1.0 - pulse;
        float w1 = 2.0 * U * pulse + 0.5;
        rgb += vec3(0.9, 0.95, 1.0) * pulse * (1.0 - smoothstep(w1 * 0.5, w1 * 0.5 + 1.6, abs(r - (1.08 + k * 5.5)) * R));
        rgb += vec3(0.92, 0.96, 1.0) * sparks(s, T, 36.0, 5.5, 0.9, 1.0) * pulse * 1.3;
    }
    if (closing > 0.0) rgb += vec3(1.0) * closing * exp(-r * r * (1.6 - closing)) * 0.9;
    rgb = 1.0 - exp(-rgb * 1.2);
    float nucleo = (1.0 - sm(0.84, 1.0, r)) * d.a * vis;
    float paso = (1.0 - nucleo) * mix(1.0, tr, fuerza);
    rgb = mix(rgb + paso * a * cap, vec3(1.0), nucleo);
    float alfa = clamp(max(1.0 - paso * (1.0 - a), max(nucleo, d.a * vis * 0.35)), 0.0, 1.0);
    fragColor = vec4(max((rgb + trama()) * b, 0.0), alfa * b) * qt_Opacity;
}
