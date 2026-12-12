/////////////////////////////////////////////////////
//// CS 8803/4803 CGAI: Final Project -- The Blue Voyage
//// Stage 1: procedural ocean (waves, reflection, wake)
//// The train is a PLACEHOLDER box for now: see "train placeholder" below.
/////////////////////////////////////////////////////

precision highp float;

varying vec2 vUv;
uniform vec2 iResolution;
uniform float iTime;

/////////////////////////////////////////////////////
//// tunable parameters
/////////////////////////////////////////////////////

//// camera: side-on, looking slightly down, horizon high in the frame
const vec3 CAM_POS = vec3(0.0, 4.4, -16.0);
const float CAM_PITCH = 0.176;          //// radians, downward
const float CAM_FOCAL = 1.8;

//// waves
const float WAVE_AMP = 0.65;            //// overall wave height multiplier
const float WAVE_SPEED = 1.0;           //// how fast the wave shapes evolve
const float TRAIN_SPEED = 2.5;          //// train moves toward -x; the camera follows it

//// palette (display colors, no tone mapping)
const vec3 WATER_DEEP = vec3(0.15, 0.54, 0.70);
const vec3 WATER_SHALLOW = vec3(0.20, 0.66, 0.72);
const vec3 HAZE_COLOR = vec3(0.66, 0.83, 0.84);
const vec3 SKY_TOP = vec3(0.30, 0.66, 0.78);
const vec3 SKY_HORIZON = vec3(0.74, 0.86, 0.86);
const vec3 CLOUD_LIT = vec3(0.97, 0.94, 0.87);
const vec3 CLOUD_SHADE = vec3(0.68, 0.67, 0.70);
const vec3 FOAM_COLOR = vec3(0.93, 0.97, 0.96);

const vec3 SUN_DIR = normalize(vec3(-0.45, 0.75, -0.5));

/////////////////////////////////////////////////////
//// noise
/////////////////////////////////////////////////////

float hash(vec2 p)
{
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p)
{
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p)
{
    float v = 0.0;
    float a = 0.5;
    for(int i = 0; i < 4; i++)
    {
        v += a * noise(p);
        p = p * 2.03 + vec2(17.1, 9.7);
        a *= 0.5;
    }
    return v;
}

/////////////////////////////////////////////////////
//// train placeholder
//// Replace sdfTrain() and trainColor() with the real SDF train later.
//// Everything else (reflection, wake, shadow) only talks to these two functions
//// and to the TRUCK_* contact points below.
/////////////////////////////////////////////////////

//// where the wheels touch the water (x positions along the train, z = 0)
const float TRUCK_FRONT_X = -2.3;
const float TRUCK_REAR_X = 12.0;

float sdfRoundBox(vec3 p, vec3 c, vec3 b, float r)
{
    vec3 q = abs(p - c) - b + r;
    return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}

float sdfTrain(vec3 p)
{
    //// body: front at x = -4.2, runs off the right edge of the frame
    float body = sdfRoundBox(p, vec3(5.4, 2.20, 0.0), vec3(9.6, 1.85, 1.4), 0.25);
    //// wheel blocks reaching down into the water
    float truck1 = sdfRoundBox(p, vec3(TRUCK_FRONT_X, 0.3, 0.0), vec3(1.0, 0.45, 1.2), 0.1);
    float truck2 = sdfRoundBox(p, vec3(TRUCK_REAR_X, 0.3, 0.0), vec3(1.0, 0.45, 1.2), 0.1);
    return min(body, min(truck1, truck2));
}

vec3 trainNormal(vec3 p)
{
    vec2 e = vec2(0.01, 0.0);
    return normalize(vec3(sdfTrain(p + e.xyy) - sdfTrain(p - e.xyy),
                          sdfTrain(p + e.yxy) - sdfTrain(p - e.yxy),
                          sdfTrain(p + e.yyx) - sdfTrain(p - e.yyx)));
}

vec3 trainColor(vec3 p)
{
    //// flat color bands, just enough to read as "the train" in the reflection
    vec3 albedo = vec3(0.25, 0.18, 0.17);                          //// under-frame
    if(p.y > 0.45) albedo = vec3(0.66, 0.33, 0.27);                //// lower red panel
    if(p.y > 2.2) albedo = vec3(0.93, 0.78, 0.53);                 //// cream window band
    if(p.y > 3.45) albedo = vec3(0.52, 0.22, 0.24);                //// roof

    vec3 n = trainNormal(p);
    float dif = max(dot(n, SUN_DIR), 0.0);
    return albedo * (0.72 + 0.35 * dif);
}

//// returns distance along the ray, or -1 if the train is not hit
float marchTrain(vec3 ro, vec3 rd, float tMax)
{
    float t = 0.0;
    for(int i = 0; i < 72; i++)
    {
        float d = sdfTrain(ro + rd * t);
        if(d < 0.003) return t;
        t += d;
        if(t > tMax) break;
    }
    return -1.0;
}

/////////////////////////////////////////////////////
//// sky
/////////////////////////////////////////////////////

//// cloudAmount: 1 for the sky itself, lower for the softened copy mirrored in the water
vec3 skyColor(vec3 rd, float cloudAmount)
{
    float y = max(rd.y, 0.0);
    vec3 col = mix(SKY_HORIZON, SKY_TOP, smoothstep(0.0, 0.16, y));

    //// stylized cumulus bank sitting low over the horizon
    vec2 cuv = vec2(atan(rd.x, rd.z) * 7.0 + iTime * 0.006, y * 30.0);
    float c = fbm(cuv + vec2(3.0, 1.0));
    float band = smoothstep(0.012, 0.030, y) * (1.0 - smoothstep(0.25, 0.50, y));
    float cover = smoothstep(0.46, 0.54, c) * band;
    //// lit on top, grey-mauve underneath
    float top = c - fbm(cuv + vec2(3.0, 1.35));
    float lit = smoothstep(-0.03, 0.07, top);
    col = mix(col, mix(CLOUD_SHADE, CLOUD_LIT, lit), cover * cloudAmount);
    return col;
}

/////////////////////////////////////////////////////
//// ocean
/////////////////////////////////////////////////////

//// distance from a water point to the train's wheel contact points, in the train frame
float truckDist(vec2 xz, float truckX)
{
    vec2 d = abs(xz - vec2(truckX, 0.0)) - vec2(1.0, 1.2);
    return length(max(d, 0.0));
}

//// wave height. xz is in the train frame; the water itself slides past in +x
float waveHeight(vec2 xz)
{
    float t = iTime * WAVE_SPEED;
    vec2 q = xz + vec2(TRAIN_SPEED * iTime, 0.0);          //// water frame

    float h = 0.0;

    //// layered swells; crests run mostly along x, so they read as horizontal streaks
    h += 0.060 * sin(q.y * 0.90 + q.x * 0.10 + t * 0.8);
    h += 0.036 * sin(q.y * 1.70 - q.x * 0.23 - t * 1.1 + 1.3);
    h += 0.020 * sin(q.y * 3.10 + q.x * 0.45 + t * 1.7 + 4.0);
    h += 0.010 * sin(q.y * 5.30 - q.x * 0.90 + t * 2.3 + 2.1);

    //// noise breaks up the regular pattern
    h += 0.110 * (fbm(vec2(q.x * 0.10, q.y * 0.65) + vec2(t * 0.03, t * 0.10)) - 0.5);
    h += 0.012 * (fbm(vec2(q.x * 0.45, q.y * 2.60) - vec2(0.0, t * 0.25)) - 0.5);

    //// ripples pushed out by the wheels, trailing behind them (+x)
    for(int i = 0; i < 2; i++)
    {
        float tx = (i == 0) ? TRUCK_FRONT_X : TRUCK_REAR_X;
        vec2 r = xz - vec2(tx, 0.0);
        r.x = (r.x > 0.0) ? r.x * 0.35 : r.x;              //// stretch the ripples backward
        float d = length(r * vec2(1.0, 1.3));
        h += 0.035 * sin(d * 5.0 - t * 5.0) * exp(-d * 0.55);
    }

    return h * WAVE_AMP;
}

vec3 waveNormal(vec2 xz, float dist)
{
    float e = 0.03 + dist * 0.004;                          //// wider taps far away = less shimmer
    float h = waveHeight(xz);
    float hx = waveHeight(xz + vec2(e, 0.0));
    float hz = waveHeight(xz + vec2(0.0, e));
    vec2 slope = vec2(hx - h, hz - h) / e;
    slope *= exp(-dist * 0.018);                            //// calm toward the horizon
    return normalize(vec3(-slope.x, 1.0, -slope.y));
}

//// white water around the wheels and the thin wash line along the train
float foamMask(vec2 xz)
{
    float t = iTime;
    vec2 q = xz + vec2(TRAIN_SPEED * t, 0.0);
    float n = fbm(vec2(q.x * 1.3, q.y * 4.0) + vec2(0.0, t * 0.3));

    float foam = 0.0;
    for(int i = 0; i < 2; i++)
    {
        float tx = (i == 0) ? TRUCK_FRONT_X : TRUCK_REAR_X;
        //// splash right at the wheels
        float d = truckDist(xz, tx);
        foam += smoothstep(0.55, 0.0, d) * smoothstep(0.30, 0.62, n + 0.25);
        //// streak dragged out behind the wheels on the camera side
        vec2 r = xz - vec2(tx, -1.55);
        float along = smoothstep(-1.4, 0.0, r.x) * exp(-max(r.x, 0.0) * 0.16);
        float across = exp(-r.y * r.y * 9.0);
        foam += along * across * smoothstep(0.40, 0.66, n);
    }
    return clamp(foam, 0.0, 1.0);
}

vec3 shadeOcean(vec3 ro, vec3 rd, float dist)
{
    vec3 p = ro + rd * dist;
    vec3 n = waveNormal(p.xz, dist);

    //// body color: deeper blue up close, turquoise further out
    float far = 1.0 - exp(-dist * 0.018);
    vec3 body = mix(WATER_DEEP, WATER_SHALLOW, far);

    //// reflection of sky and train
    vec3 r = reflect(rd, n);
    r.y = abs(r.y) + 0.02;
    r = normalize(r);
    vec3 refl = skyColor(r, 0.45);

    float fres = 0.02 + 0.98 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);

    float tr = marchTrain(p + vec3(0.0, 0.02, 0.0), r, 40.0);
    float trainMix = 0.0;
    if(tr > 0.0)
    {
        //// washed-out, pastel copy of the train, fading with the length of the reflected path
        vec3 tc = trainColor(p + r * tr);
        refl = mix(tc * 1.15, vec3(0.95, 0.90, 0.95), 0.35);
        trainMix = 0.92 * exp(-tr * 0.02);
    }

    //// bands of open water cut horizontally through the train's reflection
    vec2 q = p.xz + vec2(TRAIN_SPEED * iTime, 0.0);
    float streak = fbm(vec2(q.x * 0.12, q.y * 2.4) + vec2(0.0, iTime * 0.15));
    trainMix *= mix(0.30, 1.0, smoothstep(0.36, 0.56, streak));

    float k = max(clamp(0.26 + fres * 1.1, 0.0, 1.0), trainMix);
    vec3 col = mix(body, refl, k);

    //// sun glint
    float spec = pow(max(dot(r, SUN_DIR), 0.0), 220.0);
    col += vec3(1.0, 0.98, 0.92) * spec * 0.35;

    //// soft dark patch directly under the train
    float under = smoothstep(1.2, -0.3, sdfTrain(vec3(p.x, 0.9, p.z)));
    col *= 1.0 - 0.15 * under;

    //// foam
    col = mix(col, FOAM_COLOR, foamMask(p.xz) * 0.9);

    //// haze toward the horizon
    float haze = 1.0 - exp(-dist * 0.0045);
    col = mix(col, HAZE_COLOR, haze * haze);

    return col;
}

/////////////////////////////////////////////////////
//// main function
/////////////////////////////////////////////////////

void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 uv = (fragCoord.xy - 0.5 * iResolution.xy) / iResolution.y;

    //// camera basis
    vec3 fwd = vec3(0.0, -sin(CAM_PITCH), cos(CAM_PITCH));
    vec3 right = vec3(1.0, 0.0, 0.0);
    vec3 up = cross(fwd, right);
    vec3 ro = CAM_POS;
    vec3 rd = normalize(uv.x * right + uv.y * up + CAM_FOCAL * fwd);

    //// water plane y = 0
    float tWater = (rd.y < -0.0001) ? -ro.y / rd.y : 1.0e6;

    vec3 col;
    float tTrain = marchTrain(ro, rd, min(tWater, 60.0));
    if(tTrain > 0.0)
    {
        col = trainColor(ro + rd * tTrain);
    }
    else if(tWater < 1.0e5)
    {
        col = shadeOcean(ro, rd, tWater);
    }
    else
    {
        col = skyColor(rd, 1.0);
    }

    fragColor = vec4(col, 1.0);
}

void main()
{
    mainImage(gl_FragColor, gl_FragCoord.xy);
}
