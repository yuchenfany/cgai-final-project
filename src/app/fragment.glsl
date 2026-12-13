// CS 8803/4803 CGAI: Dream Worlds
// Train study based on Assignment 2A's SDF and ray marching.

precision highp float;

varying vec2 vUv;
uniform vec2 iResolution;
uniform float iTime;
uniform int iFrame;                  // frame index
uniform sampler2D uNoise;            // noise texture (2D), for the cloud shapes
uniform sampler2D uBlueNoise;        // blue noise texture (2D), jitters the cloud samples

// Dream Worlds train module. Y up, waterline y = 0, travel toward -X.
// Adapted from Assignment 2A's box SDF and Boolean composition.
struct TrainHit {
    float distance;
    int material;
};

// PART 0: SETUP
// train geometry, in the train's own model units
const int CAR_COUNT = 2;
const float CAR_HALF_LENGTH = 3.28;
const float CAR_EXTENSION = CAR_HALF_LENGTH - 2.60;
const float CAR_SPACING = 2.0 * CAR_HALF_LENGTH + .28;
const float WHEEL_RADIUS = 0.225;
const float WHEEL_HEIGHT = 0.19;
const float BOGIE_X = 1.73 + CAR_EXTENSION;
const float AXLE_SPACING = 0.50;

const float TRAIN_SCALE = 2.1;
const float TRAIN_SPEED = 6.6;          //// world units per second, toward -x
const float TRAIN_START_X = 18.5;       //// world x of the first car's centre when a loop starts
//// world distance covered before the loop restarts: far enough for the last car to leave the frame
const float TRAIN_TRAVEL = TRAIN_START_X + 13.0 + (float(CAR_COUNT - 1) * CAR_SPACING + CAR_HALF_LENGTH) * TRAIN_SCALE;

// camera
const vec3 CAM_POS = vec3(0.0, 2.35, -16.0);
const float CAM_SPEED = .5 * TRAIN_SPEED;
const float CAM_PITCH = 0.09233;        // horizon one-third from the top at CAM_FOCAL = 1.8
const float CAM_FOCAL = 1.8;

//// waves
const float WAVE_AMP = 0.65;            //// overall wave height multiplier
const float WAVE_SPEED = 1.0;           //// how fast the wave shapes evolve

//// splash
const float SPLASH_AMOUNT = 1.0;        //// 0 = no spray, 1 = default
const float GRAVITY = 9.8;

//// palette (display colors, no tone mapping)
const vec3 WATER_DEEP = vec3(0.15, 0.54, 0.70);
const vec3 WATER_SHALLOW = vec3(0.20, 0.66, 0.72);
const vec3 HAZE_COLOR = vec3(0.66, 0.83, 0.84);
const vec3 SKY_TOP = vec3(0.30, 0.66, 0.78);
const vec3 SKY_HORIZON = vec3(0.74, 0.86, 0.86);
const vec3 CLOUD_LIT = vec3(0.97, 0.94, 0.87);
const vec3 CLOUD_SHADE = vec3(0.68, 0.67, 0.70);

//// volumetric clouds: a slab of cloud high above the sea, far from the camera
const float CLOUD_BASE = 30.0;          //// height of the flat cloud bottoms
const float CLOUD_TOP = 95.0;          //// highest the cloud tops can reach
const float CLOUD_MAX_DIST = 1300.0;    //// how far along a ray clouds are sampled
const float CLOUD_FREQ = 0.0060;        //// smaller = bigger cloud shapes
const float CLOUD_COVER = 0.52;         //// 0 = clear sky, 1 = overcast
const float CLOUD_SIGMA = 0.9;          //// extinction per unit density: higher = more opaque
const float CLOUD_DRIFT = 2.0;          //// wind speed along x, world units per second
const vec3 FOAM_COLOR = vec3(0.93, 0.97, 0.96);

//// toward the sun; negative z is the camera's side of the train
const vec3 SUN_DIR = normalize(vec3(-0.48, 0.76, -0.68));

// NOISE
float hash1(float n)
{
    return fract(sin(n * 127.1) * 43758.5453);
}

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

// PART 1: TRAIN
float shotTime(float time) {
    // Use relative speed so the rear clears the moving camera before reset.
    return mod(time, TRAIN_TRAVEL / (TRAIN_SPEED - CAM_SPEED));
}

float trainPosition(float time) {
    return (TRAIN_START_X - shotTime(time) * TRAIN_SPEED) / TRAIN_SCALE;
}

float trainCarIndex(float trainX) {
    return clamp(floor(trainX / CAR_SPACING + .5), 0.0, float(CAR_COUNT - 1));
}

vec2 trainWheelOffset(vec2 p) {
    float bogie = p.x < 0.0 ? -BOGIE_X : BOGIE_X;
    float localX = p.x - bogie;
    float axleOffset = localX < 0.0 ? -.5 * AXLE_SPACING : .5 * AXLE_SPACING;
    return vec2(localX - axleOffset, p.y - WHEEL_HEIGHT);
}

float trainBox(vec3 p, vec3 halfSize) {
    vec3 d = abs(p) - halfSize;
    return length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0);
}

float trainRoundedBox(vec3 p, vec3 halfSize, float radius) {
    return trainBox(p, halfSize - radius) - radius;
}

float trainCylinder(vec3 p, float radius, float halfDepth) {
    vec2 d = vec2(length(p.xy) - radius, abs(p.z) - halfDepth);
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

void trainUnion(inout TrainHit hit, float distance, int material) {
    if (distance < hit.distance) hit = TrainHit(distance, material);
}

// Stable variation keyed to the carriage and seat, independent of time.
float passengerRandom(float seed) {
    vec3 p = fract(vec3(seed) * vec3(.1031, .11369, .13787));
    p += dot(p, p.yzx + 19.19);
    return fract((p.x + p.y) * p.z);
}

float passengerEllipsoid(vec3 p, vec3 radii) {
    return (length(p / radii) - 1.0) * min(radii.x, min(radii.y, radii.z));
}

void trainPassenger(inout TrainHit hit, vec3 p, float windowX, float seed) {
    bool standing = passengerRandom(seed + 113.0) > .52;
    float height = mix(-.015, .015, passengerRandom(seed + 17.0));
    float offset = mix(-.121, .121, passengerRandom(seed + 31.0));
    float depth = mix(-.27, .20, passengerRandom(seed + 49.0));
    float build = passengerRandom(seed + 63.0);
    float lean = mix(-.27, .27, passengerRandom(seed + 91.0));
    vec3 q = p - vec3(windowX + offset, (standing ? 1.213 : .974) + height, depth);

    // A rounded, tapered torso narrows toward the head. Its top
    // overlaps the head directly, giving the silhouette no neck gap.
    if (standing) {
        float taper = mix(.30, .42, build);
        float shoulderX = q.x - lean * .11;
        float sides = (abs(shoulderX) + taper * q.y - .082)
                      / sqrt(1.0 + taper * taper);
        float torso = max(max(sides, q.y - .111), max(-q.y - .22, abs(q.z) - .075));
        trainUnion(hit, torso - .012, 10);
    } else {
        // The sill hides most of the seated torso. Its tapered top
        // overlaps the head so a sliver of shoulders remains visible.
        float shoulderX = q.x - lean * .13;
        float taper = mix(.54, .68, build);
        float sides = (abs(shoulderX) + taper * (q.y - .166) - .031)
                      / sqrt(1.0 + taper * taper);
        float torso = max(max(sides, q.y - .166), max(-q.y - .15, abs(q.z) - .070));
        trainUnion(hit, torso - .010, 10);
    }

    vec3 head = q - vec3(lean * .13, standing ? .166 : .222, .005);
    float c = cos(lean);
    float sn = sin(lean);
    head.xy = mat2(c, -sn, sn, c) * head.xy;
    float headRadius = mix(.056, .076, passengerRandom(seed + 143.0));
    float headHeight = mix(.071, .084, passengerRandom(seed + 159.0));
    float face = passengerEllipsoid(head, vec3(headRadius, headHeight, .058));
    trainUnion(hit, face, 10);

    float hair = passengerEllipsoid(head - vec3(0, .027, -.008),
                                      vec3(headRadius * 1.04, headHeight * .80, .059));
    trainUnion(hit, hair, 10);
}

TrainHit mapTrainCar(vec3 p, float car, bool hasCab, bool includeGlass) {
    vec3 side = vec3(p.xy, abs(p.z));
    float body = trainRoundedBox(p - vec3(0, 1.02, 0), vec3(CAR_HALF_LENGTH, .66, .55), .15);
    float cabSlope = (-p.x - (2.55 + CAR_EXTENSION) + .41 * (p.y - .49)) / sqrt(1.0 + .41 * .41);
    if (hasCab) body = max(body, cabSlope);

    // Hollow the cabin, leaving walls, a floor and a ceiling.
    float cabin = trainRoundedBox(p - vec3(.04, 1.13, 0),
                                 vec3(2.37 + CAR_EXTENSION, .44, .43), .065);
    body = max(body, -cabin);

    // Add a fifth pane at the existing width and spacing.
    float windowIndex = clamp(floor(p.x / .86 + 2.5), 0.0, 4.0);
    float windowX = (windowIndex - 2.0) * .86;
    // Leave a little extra space between the cab-side door and its nearest panes.
    if (hasCab) windowX += .04 * max(2.0 - windowIndex, 0.0);
    float endDoorX = 2.49;
    float frontDoorX = hasCab ? -2.28 : -endDoorX;
    float doorX = p.x < 0.0 ? frontDoorX : endDoorX;
    bool cab = hasCab && p.x < -2.51;
    bool frontDoor = hasCab ? (!cab && p.x < -2.095) : p.x < -2.16;
    bool isDoor = frontDoor || p.x > 2.16;
    if (cab) windowX = -2.70;
    if (isDoor) windowX = doorX;
    float width = isDoor ? .151 : (cab ? .125 : .343);
    float height = isDoor ? .190 : .225;
    vec3 aperture = p - vec3(windowX, 1.29, 0);
    if (cab) aperture.x -= .24 * (p.y - 1.29);
    float cutout = trainRoundedBox(aperture, vec3(width, height, .67), .045);
    TrainHit hit = TrainHit(max(body, -cutout), p.y > 1.045 ? 1 : 0);
    vec3 pane = vec3(aperture.xy, abs(p.z) - .55);
    float frame = trainRoundedBox(pane, vec3(width + .023, height + .023, .038), .027);
    float opening = trainRoundedBox(pane, vec3(width - .027, height - .027, .073), .034);
    frame = max(frame, -opening);
    if (cab) frame = max(frame, cabSlope);
    trainUnion(hit, frame, 2);
    if (includeGlass) {
        float glass = trainRoundedBox(pane + vec3(0, 0, .016),
                                     vec3(width - .020, height - .020, .008), .007);
        if (cab) glass = max(glass, cabSlope);
        trainUnion(hit, glass, 3);
    }

    vec3 door = side - vec3(doorX, 1.04, .545);
    float doorHalfWidth = hasCab && doorX < 0.0 ? .184 : .224;
    float doorPanel = trainRoundedBox(door, vec3(doorHalfWidth, .474, .027), .022);
    trainUnion(hit, max(doorPanel, -cutout), 8);
    trainUnion(hit, trainRoundedBox(door - vec3(p.x < 0.0 ? -.135 : .135, -.047, .031),
               vec3(.041, .015, .015), .012), 5);

    // Riders are evaluated only for transmission rays.
    if (!includeGlass && !cab && !isDoor) {
        float seed = 5.0 * car + windowIndex + 1.0;
        if (passengerRandom(seed) > .29) {
            trainPassenger(hit, p, windowX, seed);
        }
    }

    float roof = trainRoundedBox(p - vec3(0, 1.65, 0), vec3(2.59 + CAR_EXTENSION, .173, .566), .166);
    if (hasCab) roof = max(roof, cabSlope);
    trainUnion(hit, roof, 4);
    trainUnion(hit, trainRoundedBox(p - vec3(.55, 1.82, 0),
               vec3(.78, .073, .24), .056), 4);
    trainUnion(hit, trainRoundedBox(side - vec3(0, .986, .544),
               vec3(2.47 + CAR_EXTENSION, .028, .025), .018), 5);
    trainUnion(hit, trainRoundedBox(p - vec3(0, .38, 0),
               vec3(2.31 + CAR_EXTENSION, .145, .35), .06), 6);

    vec3 bogie = vec3(abs(p.x) - BOGIE_X, p.y - .35, abs(p.z) - .38);
    trainUnion(hit, trainRoundedBox(bogie, vec3(.47, .10, .106), .056), 6);
    vec3 wheel = vec3(trainWheelOffset(p.xy), abs(p.z) - .38);
    trainUnion(hit, trainCylinder(wheel, WHEEL_RADIUS, .105), 6);
    trainUnion(hit, trainCylinder(wheel - vec3(0, 0, .104), .158, .019), 7);
    trainUnion(hit, trainCylinder(wheel - vec3(0, 0, .123), .052, .015), 6);
    if (hasCab) {
        vec3 lamp = p - vec3(-2.43 - CAR_EXTENSION, .78, .13);
        trainUnion(hit, trainCylinder(lamp.yzx, .098, .045), 5);
    }
    return hit;
}

TrainHit mapTrainLayer(vec3 worldPosition, float time, bool includeGlass) {
    vec3 p = worldPosition - vec3(trainPosition(time), 0, 0);
    float car = trainCarIndex(p.x);
    vec3 carPosition = p - vec3(car * CAR_SPACING, 0, 0);
    bool rearCar = car == float(CAR_COUNT - 1);
    if (rearCar) carPosition.x = -carPosition.x;
    TrainHit hit = mapTrainCar(carPosition, car, car == 0.0 || rearCar, includeGlass);
    // Query the nearest coupler, bounded to the gaps between carriages.
    float gap = clamp(floor(p.x / CAR_SPACING), 0.0, float(CAR_COUNT - 2));
    trainUnion(hit, trainRoundedBox(p - vec3((gap + .5) * CAR_SPACING, .36, 0),
               vec3(.35, .082, .12), .04), 6);
    return hit;
}

TrainHit mapTrain(vec3 worldPosition, float time) {
    return mapTrainLayer(worldPosition, time, true);
}

vec3 trainLayerNormal(vec3 p, float time, bool includeGlass) {
    const vec3 e = vec3(.002, 0, 0);
    return normalize(vec3(
        mapTrainLayer(p + e.xyy, time, includeGlass).distance - mapTrainLayer(p - e.xyy, time, includeGlass).distance,
        mapTrainLayer(p + e.yxy, time, includeGlass).distance - mapTrainLayer(p - e.yxy, time, includeGlass).distance,
        mapTrainLayer(p + e.yyx, time, includeGlass).distance - mapTrainLayer(p - e.yyx, time, includeGlass).distance
    ));
}

vec3 trainNormal(vec3 p, float time) {
    return trainLayerNormal(p, time, true);
}

vec3 trainAlbedo(int material, vec3 worldPosition, float time) {
    vec3 p = worldPosition - vec3(trainPosition(time), 0, 0);
    if (material == 0) {
        float seam = smoothstep(.025, .085, abs(fract(p.x * 8.0) - .5));
        return vec3(.37, .16, .22) * mix(.70, 1.0, seam);
    }
    if (material == 1) return vec3(.91, .77, .56);
    if (material == 2) return vec3(.066, .139, .154);
    if (material == 3) return vec3(.70, .88, .89);
    if (material == 4) return vec3(.115, .083, .117);
    if (material == 5) return vec3(.84, .48, .18);
    if (material == 8) return vec3(.64, .39, .22);
    if (material == 7) {
        float carX = p.x - trainCarIndex(p.x) * CAR_SPACING;
        vec2 hub = trainWheelOffset(vec2(carX, p.y));
        float angle = atan(hub.y, hub.x + .00001) - (TRAIN_SPEED / TRAIN_SCALE) * time / WHEEL_RADIUS;
        float spoke = smoothstep(.55, .88, cos(angle * 6.0));
        float rim = smoothstep(.122, .146, length(hub));
        return mix(vec3(.10, .14, .15), vec3(.38, .43, .40), max(spoke, rim));
    }
    return vec3(.085, .113, .12);
}

// Assignment 2A sphere tracing adapted to the moving train SDF.
TrainHit traceTrain(vec3 origin, vec3 direction, float time, bool includeGlass, out float distance) {
    distance = 0.0;
    for (int step = 0; step < 96; ++step) {
        TrainHit hit = mapTrainLayer(origin + distance * direction, time, includeGlass);
        if (hit.distance < .001) return hit;
        distance += hit.distance * .82;
        if (distance > 34.0) break;
    }
    return TrainHit(distance, -1);
}

// Direction from the surface toward the sun. Negative Z puts it
// on the camera side of the train, with X/Y placing it upper left.
const vec3 TRAIN_SUN = SUN_DIR;
const float SHADOW_POLE_Z = -4.8; // On the camera side of the train.
const float SHADOW_POLE_HEIGHT = 8.4;
// Repeat the fixed poles along the route, in train model units.
const float SHADOW_POLE_SPACING = 7.05;
const float SHADOW_POLE_RADIUS = .21;

float trainSunVisibility(vec3 p) {
    // Look from the train toward the sun and intersect the line of
    // poles at a fixed world-space Z. This projection also lets the
    // shadow shift across surfaces with different depths.
    float distanceToPoles = (SHADOW_POLE_Z - p.z) / TRAIN_SUN.z;
    vec2 projected = p.xy + distanceToPoles * TRAIN_SUN.xy;
    float nearestPoleX = SHADOW_POLE_SPACING
        * floor(projected.x / SHADOW_POLE_SPACING + .5);
    float horizontalEdge = abs(projected.x - nearestPoleX) - SHADOW_POLE_RADIUS;
    float verticalEdge = max(-projected.y, projected.y - SHADOW_POLE_HEIGHT);
    float edge = max(horizontalEdge, verticalEdge);
    float penumbra = .035 + .021 * max(distanceToPoles, 0.0);
    return smoothstep(-penumbra, penumbra, edge);
}

vec3 shadeTrain(int material, vec3 p, vec3 direction, float time, bool includeGlass) {
    if (material == 10) return vec3(.011, .011, .012);
    vec3 normal = trainLayerNormal(p, time, includeGlass);
    vec3 light = normalize(TRAIN_SUN);
    float diffuse = max(0.0, dot(light, normal));
    float specular = pow(max(0.0, dot(normal, normalize(light - direction))), 32.0);
    float sun = trainSunVisibility(p);
    vec3 ambient = vec3(.37, .39, .43);
    vec3 direct = vec3(1.0, .94, .82) * (.82 * diffuse * sun);
    return trainAlbedo(material, p, time) * (ambient + direct) + .12 * specular * sun;
}

//// world x of the first car's centre, set once per pixel in mainImage
float gTrainX = 0.0;

//// world xz -> world-sized coordinates relative to the first car's centre
vec2 toTrain(vec2 xz)
{
    return xz - vec2(gTrainX, 0.0);
}

bool trainBounds(vec3 o, vec3 d, float time)
{
    float x0 = trainPosition(time);
    vec3 lo = vec3(x0 - CAR_HALF_LENGTH - .15, -0.06, -0.63);
    vec3 hi = vec3(x0 + float(CAR_COUNT - 1) * CAR_SPACING + CAR_HALF_LENGTH + .15, 2.0, 0.63);
    vec3 dd = d + vec3(1.0e-6) * (1.0 - step(vec3(1.0e-6), abs(d)));
    vec3 t0 = (lo - o) / dd;
    vec3 t1 = (hi - o) / dd;
    vec3 tn = min(t0, t1);
    vec3 tf = max(t0, t1);
    float tNear = max(tn.x, max(tn.y, tn.z));
    float tFar = min(tf.x, min(tf.y, tf.z));
    return tFar >= max(tNear, 0.0);
}

vec3 toDisplay(vec3 linearColor)
{
    return pow(clamp(linearColor, 0.0, 1.0), vec3(1.0 / 2.2));
}

vec3 trainPixel(vec3 o, vec3 d, float time, float maxDist, out bool hitTrain)
{
    hitTrain = false;
    if(!trainBounds(o, d, time)) return vec3(0.0);

    float dist;
    TrainHit hit = traceTrain(o, d, time, true, dist);
    if(hit.material < 0 || dist > maxDist) return vec3(0.0);
    hitTrain = true;

    vec3 p = o + dist * d;
    vec3 color;
    if(hit.material == 3)
    {
        //// glass: look through at the interior and passengers, or the sea beyond
        vec3 normal = trainNormal(p, time);
        vec3 inside = p + d * 0.004;
        float throughDistance;
        color = vec3(0.30, 0.62, 0.70);
        TrainHit through = traceTrain(inside, d, time, false, throughDistance);
        if(through.material >= 0)
        {
            color = shadeTrain(through.material, inside + d * throughDistance, d, time, false);
        }
        float fresnel = 0.065 + 0.5 * pow(1.0 - abs(dot(normal, d)), 5.0);
        float localX = p.x - trainPosition(time);
        float streak = 1.0 - smoothstep(0.016, 0.056, abs(fract(localX * 1.13 - p.y * 0.63) - 0.51));
        float sun = trainSunVisibility(p);
        vec3 transmitted = color * trainAlbedo(3, p, time) * mix(0.82, 1.0, sun);
        float glassReflection = fresnel + 0.25 * streak * sun;
        color = mix(transmitted, vec3(0.86, 0.93, 0.99), glassReflection);
    }
    else
    {
        color = shadeTrain(hit.material, p, d, time, true);
    }
    return toDisplay(color);
}

bool trainReflection(vec3 o, vec3 d, float time, out vec3 color, out float dist)
{
    color = vec3(0.0);
    dist = 0.0;
    if(!trainBounds(o, d, time)) return false;
    TrainHit hit = traceTrain(o, d, time, true, dist);
    if(hit.material < 0) return false;
    color = toDisplay(shadeTrain(hit.material, o + dist * d, d, time, true));
    return true;
}

//// the six bogies (wheel sets) nearest to a train-frame x: both bogies of the nearest
//// car and of the car on either side. Returns the bogie's train-frame x in world units;
//// valid is 0 for cars that do not exist.
float nearBogie(float lx, int i, out float valid)
{
    float fi = float(i);
    float pair = floor(fi * 0.5);
    float car = trainCarIndex(lx / TRAIN_SCALE) + pair - 1.0;
    float side = (fi - 2.0 * pair) * 2.0 - 1.0;
    valid = (car >= 0.0 && car <= float(CAR_COUNT - 1)) ? 1.0 : 0.0;
    return (car * CAR_SPACING + side * BOGIE_X) * TRAIN_SCALE;
}


// PART 2: SKY + CLOUDS
// Adapated from Assignment 3A (volumetric rendering)
vec3 skyGradient(vec3 rd)
{
    return mix(SKY_HORIZON, SKY_TOP, smoothstep(0.0, 0.16, max(rd.y, 0.0)));
}

// 3D value noise in 0..1 using a 2D noise texture (from A3A).
float noise3(vec3 x)
{
    vec3 p = floor(x);
    vec3 f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    vec2 uv = (p.xy + vec2(37.0, 239.0) * p.z) + f.xy;
    vec2 tex = textureLod(uNoise, (uv + 0.5) / 256.0, 0.0).yx;
    return mix(tex.x, tex.y, f.z);
}

// Blue noise in 0..1 with per-frame rotation (from A3A).
float blueNoise(vec2 pixelPos)
{
    const float c_goldenRatioConjugate = 0.61803398875;
    float val = texture2D(uBlueNoise, pixelPos / 1024.0).r;
    float frame = mod(float(iFrame), 64.0);
    return fract(val + frame * c_goldenRatioConjugate);
}

vec2 intersectAABB(vec3 rayOrigin, vec3 rayDir, vec3 boxMin, vec3 boxMax)
{
    vec3 dd = rayDir + vec3(1.0e-6) * (1.0 - step(vec3(1.0e-6), abs(rayDir)));
    vec3 t0 = (boxMin - rayOrigin) / dd;
    vec3 t1 = (boxMax - rayOrigin) / dd;
    vec3 tMin = min(t0, t1);
    vec3 tMax = max(t0, t1);
    float tNear = max(max(tMin.x, tMin.y), tMin.z);
    float tFar = min(min(tMax.x, tMax.y), tMax.z);
    return vec2(tNear, tFar);
}

float cloudDensity(vec3 p, int octaves)
{
    float h = (p.y - CLOUD_BASE) / (CLOUD_TOP - CLOUD_BASE);
    if(h < 0.0 || h > 1.0) return 0.0;

    vec3 q = p * CLOUD_FREQ + vec3(-iTime * CLOUD_DRIFT * CLOUD_FREQ, 0.0, 0.0);
    q.y *= 1.3;

    float n = 0.0;
    float amp = 0.5;
    for(int i = 0; i < 4; i++)
    {
        if(i >= octaves) break;
        n += amp * noise3(q);
        q = q * 2.07 + vec3(11.3, 5.1, 7.9);
        amp *= 0.5;
    }
    if(octaves < 4) n += amp;                              //// keep the average level when octaves are dropped

    //// the amount of noise needed to form cloud grows with height:
    //// wide flat bases, narrower billowing tops
    float threshold = mix(1.0 - CLOUD_COVER, 1.0 - 0.55 * CLOUD_COVER, h);
    float d = (n - threshold) * smoothstep(0.0, 0.08, h);
    return max(d, 0.0);
}

float cloudLightmarch(vec3 p)
{
    float light = 0.0;
    float lightStep = 5.0;
    vec3 lightP = p;
    for(int n = 0; n < 4; n++)
    {
        lightP += SUN_DIR * lightStep;
        light += cloudDensity(lightP, 2) * lightStep;
        lightStep *= 2.0;
    }
    return exp(-light * 0.10);
}

vec4 sampleCloud(vec3 p, bool detailed)
{
    float dens = cloudDensity(p, detailed ? 4 : 3);
    if(dens <= 0.0) return vec4(0.0);

    float h = (p.y - CLOUD_BASE) / (CLOUD_TOP - CLOUD_BASE);
    //// cheap version lights by height only; the detailed one marches toward the sun
    float lightT = detailed ? cloudLightmarch(p) : smoothstep(0.0, 0.55, h);
    vec3 rgb = mix(CLOUD_SHADE, CLOUD_LIT, lightT);
    rgb *= mix(0.90, 1.0, smoothstep(0.0, 0.4, h));        //// slightly darker flat bases
    return vec4(rgb, dens * CLOUD_SIGMA);
}

vec4 renderClouds(vec3 ro, vec3 rd, vec2 fragCoord, bool detailed)
{
    vec3 boxMin = vec3(-1.0e5, CLOUD_BASE, -1.0e5);
    vec3 boxMax = vec3(1.0e5, CLOUD_TOP, 1.0e5);
    vec2 box = intersectAABB(ro, rd, boxMin, boxMax);
    float tNear = max(box.x, 0.0);
    float tFar = min(box.y, CLOUD_MAX_DIST);
    if(tNear >= tFar) return vec4(0.0);

    const int VIEW_SAMPLES = 48;
    const int REFLECTION_SAMPLES = 12;
    int nSamples = detailed ? VIEW_SAMPLES : REFLECTION_SAMPLES;
    float dt = (tFar - tNear) / float(nSamples);
    float jitter = blueNoise(fragCoord + vec2(123.0));

    vec3 color = vec3(0.0);
    float T = 1.0;
    for(int i = 0; i < VIEW_SAMPLES; i++)
    {
        if(i >= nSamples || T < 0.02) break;
        float t = tNear + (float(i) + jitter) * dt;
        vec4 s = sampleCloud(ro + t * rd, detailed);
        if(s.a <= 0.0) continue;

        //// distant cloud fades into the horizon haze
        s.rgb = mix(s.rgb, SKY_HORIZON, 1.0 - exp(-t * 0.00045));

        float segT = exp(-s.a * dt);
        color += T * (1.0 - segT) * s.rgb;
        T *= segT;
    }
    return vec4(color, 1.0 - T);
}

vec3 skyColor(vec3 ro, vec3 rd, float cloudAmount, bool detailed)
{
    vec3 col = skyGradient(rd);
    if(rd.y <= 0.0) return col;
    vec4 cloud = renderClouds(ro, rd, gl_FragCoord.xy, detailed);
    return col * (1.0 - cloud.a * cloudAmount) + cloud.rgb * cloudAmount;
}

// PART 3: OCEAN
//// distance from a water point to a bogie's footprint, in the train frame (world units)
float bogieDist(vec2 xz, float bogieX)
{
    vec2 d = abs(xz - vec2(bogieX, 0.0)) - vec2(1.5, 1.0);
    return length(max(d, 0.0));
}

//// wave height at a world position
float waveHeight(vec2 xz)
{
    float t = iTime * WAVE_SPEED;
    vec2 q = xz;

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
    vec2 l = toTrain(xz);
    for(int i = 0; i < 6; i++)
    {
        float valid;
        float bx = nearBogie(l.x, i, valid);
        vec2 r = l - vec2(bx, 0.0);
        r.x = (r.x > 0.0) ? r.x * 0.35 : r.x;
        float d = length(r * vec2(1.0, 1.3));
        h += valid * 0.035 * sin(d * 5.0 - t * 5.0) * exp(-d * 0.7);
    }

    return h * WAVE_AMP;
}

vec3 waveNormal(vec2 xz, float dist)
{
    float e = 0.03 + dist * 0.004;
    float h = waveHeight(xz);
    float hx = waveHeight(xz + vec2(e, 0.0));
    float hz = waveHeight(xz + vec2(0.0, e));
    vec2 slope = vec2(hx - h, hz - h) / e;
    slope *= exp(-dist * 0.018);
    return normalize(vec3(-slope.x, 1.0, -slope.y));
}

float foamMask(vec2 xz)
{
    float t = iTime;
    vec2 l = toTrain(xz);

    float trail = fbm(vec2(xz.x * 1.3, xz.y * 4.0) + vec2(0.0, t * 0.3));
    float churn = fbm(vec2(l.x * 2.2 - t * 3.5, l.y * 5.0 + t * 0.6));

    float foam = 0.0;
    for(int i = 0; i < 6; i++)
    {
        float valid;
        float bx = nearBogie(l.x, i, valid);

        float d = bogieDist(l, bx);
        float reach = 0.42 + 0.14 * sin(t * 7.0 + bx) + 0.08 * sin(t * 11.3);
        foam += valid * smoothstep(reach, 0.0, d) * smoothstep(0.36, 0.58, churn);

        vec2 r = l - vec2(bx, -1.2);
        float along = smoothstep(-1.4, 0.0, r.x) * exp(-max(r.x, 0.0) * 0.16);
        float across = exp(-r.y * r.y * 9.0);
        foam += valid * along * across * smoothstep(0.46, 0.66, mix(trail, churn, exp(-max(r.x, 0.0) * 0.8)));
    }
    return clamp(foam, 0.0, 1.0);
}

float splashSpray(vec3 ro, vec3 rd)
{
    const int N = 24;
    float alpha = 0.0;

    float tSide = (-1.3 - ro.z) / rd.z;
    float lx = ro.x + rd.x * tSide - gTrainX;

    for(int i = 1; i < 5; i++)
    {
        float valid;
        float bx = nearBogie(lx, i, valid);
        if(valid < 0.5) continue;
        for(int j = 0; j < N; j++)
        {
            float id = float(j) + floor(bx * 3.0 + 0.5) * 7.0;

            bool clump = j < 7;
            float vy = clump ? 1.2 + 1.0 * hash1(id * 1.7) : 2.0 + 2.6 * hash1(id * 1.7);
            float life = 2.0 * vy / GRAVITY;

            float tt = iTime / life + hash1(id * 3.1);
            float cycle = floor(tt);
            float age = fract(tt) * life;

            float h1 = hash(vec2(id, cycle));
            float h2 = hash(vec2(cycle, id + 11.0));
            float h3 = hash(vec2(id + 5.0, cycle + 3.0));

            float wheel = (h1 < 0.5) ? -0.52 : 0.52;
            vec3 emit = vec3(gTrainX + bx + wheel + (h2 - 0.5) * 0.4, 0.0, -1.3 - h3 * 0.2);
            vec3 vel = vec3(TRAIN_SPEED * (0.30 + 0.55 * h2), vy, -(0.3 + 1.3 * h3));
            vec3 pos = emit + vel * age - vec3(0.0, 0.5 * GRAVITY * age * age, 0.0);

            float radius = clump ? 0.13 + 0.09 * h1 : 0.035 + 0.05 * h3;
            radius *= 1.0 - 0.45 * (age / life);

            vec3 d = pos - ro;
            float miss = length(d - rd * dot(d, rd));
            alpha = max(alpha, smoothstep(radius, radius * 0.45, miss));
        }
    }
    return alpha * SPLASH_AMOUNT;
}

vec3 shadeOcean(vec3 ro, vec3 rd, float dist)
{
    vec3 p = ro + rd * dist;
    vec3 n = waveNormal(p.xz, dist);

    float far = 1.0 - exp(-dist * 0.018);
    vec3 body = mix(WATER_DEEP, WATER_SHALLOW, far);

    // reflection
    vec3 r = reflect(rd, n);
    r.y = abs(r.y) + 0.02;
    r = normalize(r);
    vec3 refl = skyColor(p, r, 0.45, false);

    float fres = 0.02 + 0.98 * pow(1.0 - max(dot(-rd, n), 0.0), 5.0);

    vec3 tc;
    float trModel;
    float trainMix = 0.0;
    if (trainReflection((p + vec3(0.0, 0.02, 0.0)) / TRAIN_SCALE, r, iTime, tc, trModel))
    {
        float tr = trModel * TRAIN_SCALE;
        refl = mix(tc * 1.15, vec3(0.95, 0.90, 0.95), 0.35);
        trainMix = 0.92 * exp(-tr * 0.02);
    }

    vec2 q = p.xz;
    float streak = fbm(vec2(q.x * 0.12, q.y * 2.4) + vec2(0.0, iTime * 0.15));
    trainMix *= mix(0.30, 1.0, smoothstep(0.36, 0.56, streak));

    float k = max(clamp(0.26 + fres * 1.1, 0.0, 1.0), trainMix);
    vec3 col = mix(body, refl, k);

    float spec = pow(max(dot(r, SUN_DIR), 0.0), 220.0);
    col += vec3(1.0, 0.98, 0.92) * spec * 0.35;

    float trainFront = gTrainX - CAR_HALF_LENGTH * TRAIN_SCALE;
    float trainRear = gTrainX + (float(CAR_COUNT - 1) * CAR_SPACING + CAR_HALF_LENGTH) * TRAIN_SCALE;
    float footprint = max(abs(p.z) - 1.15, max(trainFront - p.x, p.x - trainRear));
    float under = smoothstep(1.2, -0.3, footprint);
    col *= 1.0 - 0.15 * under;

    col = mix(col, FOAM_COLOR, foamMask(p.xz) * 0.9);

    //// haze toward the horizon
    float haze = 1.0 - exp(-dist * 0.0045);
    col = mix(col, HAZE_COLOR, haze * haze);

    return col;
}

// PART 4: MAIN FUNCTION
void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 uv = (fragCoord.xy - 0.5 * iResolution.xy) / iResolution.y;

    //// camera basis
    vec3 fwd = vec3(0.0, -sin(CAM_PITCH), cos(CAM_PITCH));
    vec3 right = vec3(1.0, 0.0, 0.0);
    vec3 up = cross(fwd, right);
    vec3 ro = CAM_POS - vec3(CAM_SPEED * shotTime(iTime), 0.0, 0.0);

    gTrainX = trainPosition(iTime) * TRAIN_SCALE;
    vec3 rd = normalize(uv.x * right + uv.y * up + CAM_FOCAL * fwd);

    float tWater = (rd.y < -0.0001) ? -ro.y / rd.y : 1.0e6;

    bool hitTrain;
    vec3 col = trainPixel(ro / TRAIN_SCALE, rd, iTime, tWater / TRAIN_SCALE, hitTrain);
    if (hitTrain)
    {
        // do nothing
    }
    else if(tWater < 1.0e5)
    {
        col = shadeOcean(ro, rd, tWater);
    }
    else
    {
        col = skyColor(ro, rd, 1.0, true);
    }

    col = mix(col, FOAM_COLOR, splashSpray(ro, rd));

    fragColor = vec4(col, 1.0);
}

void main()
{
    mainImage(gl_FragColor, gl_FragCoord.xy);
}
