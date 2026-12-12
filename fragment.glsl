// CS 8803/4803 CGAI: Dream Worlds
// Train study based on Assignment 2A's SDF and ray marching.

precision highp float;

varying vec2 vUv;
uniform vec2 iResolution;
uniform float iTime;

// Dream Worlds train module. Y up, waterline y = 0, travel toward -X.
// Adapted from Assignment 2A's box SDF and Boolean composition.
struct TrainHit {
    float distance;
    int material;
};

const float TRAIN_DURATION = 23.0;
const float TRAIN_SPEED = 3.0;
const int CAR_COUNT = 10;
const float CAR_SPACING = 5.48;
const float WHEEL_RADIUS = 0.225;
const float WHEEL_HEIGHT = 0.19;
const float BOGIE_X = 1.73;
const float AXLE_SPACING = 0.50;

float trainPosition(float time) {
    return 10.1 - TRAIN_SPEED * time;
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
    float body = trainRoundedBox(p - vec3(0, 1.02, 0), vec3(2.60, .66, .55), .15);
    float cabSlope = (-p.x - 2.55 + .41 * (p.y - .49)) / sqrt(1.0 + .41 * .41);
    if (hasCab) body = max(body, cabSlope);

    // Hollow the cabin, leaving walls, a floor and a ceiling.
    float cabin = trainRoundedBox(p - vec3(.04, 1.13, 0),
                                 vec3(2.37, .44, .43), .065);
    body = max(body, -cabin);

    float windowIndex = clamp(floor((p.x + 1.55) / .86), 0.0, 3.0);
    float windowX = -1.12 + windowIndex * .86;
    bool cab = hasCab && p.x < -1.64;
    bool isDoor = p.x > 1.89;
    if (cab) windowX = -1.97;
    if (isDoor) windowX = 2.16;
    float width = isDoor ? .151 : (cab ? .229 : .343);
    float height = isDoor ? .190 : .225;
    vec3 aperture = p - vec3(windowX, 1.29, 0);
    if (cab) aperture.x -= .24 * (p.y - 1.29);
    float cutout = trainRoundedBox(aperture, vec3(width, height, .67), .045);
    TrainHit hit = TrainHit(max(body, -cutout), p.y > 1.045 ? 1 : 0);
    vec3 pane = vec3(aperture.xy, abs(p.z) - .55);
    float frame = trainRoundedBox(pane, vec3(width + .023, height + .023, .038), .027);
    float opening = trainRoundedBox(pane, vec3(width - .027, height - .027, .073), .034);
    trainUnion(hit, max(frame, -opening), 2);
    if (includeGlass) {
        trainUnion(hit, trainRoundedBox(pane + vec3(0, 0, .016),
                   vec3(width - .020, height - .020, .008), .007), 3);
    }

    vec3 door = side - vec3(2.16, 1.04, .545);
    float doorPanel = trainRoundedBox(door, vec3(.224, .474, .027), .022);
    trainUnion(hit, max(doorPanel, -cutout), 8);
    trainUnion(hit, trainRoundedBox(door - vec3(.135, -.047, .031),
               vec3(.041, .015, .015), .012), 5);

    // Riders are evaluated only for transmission rays.
    if (!includeGlass && !cab && !isDoor) {
        float seed = 5.0 * car + windowIndex + 1.0;
        if (passengerRandom(seed) > .29) {
            trainPassenger(hit, p, windowX, seed);
        }
    }

    float roof = trainRoundedBox(p - vec3(0, 1.65, 0), vec3(2.59, .173, .566), .166);
    if (hasCab) roof = max(roof, cabSlope);
    trainUnion(hit, roof, 4);
    trainUnion(hit, trainRoundedBox(p - vec3(.55, 1.82, 0),
               vec3(.78, .073, .24), .056), 4);
    trainUnion(hit, trainRoundedBox(side - vec3(0, .986, .544),
               vec3(2.47, .028, .025), .018), 5);
    trainUnion(hit, trainRoundedBox(p - vec3(0, .38, 0),
               vec3(2.31, .145, .35), .06), 6);

    vec3 bogie = vec3(abs(p.x) - BOGIE_X, p.y - .35, abs(p.z) - .38);
    trainUnion(hit, trainRoundedBox(bogie, vec3(.47, .10, .106), .056), 6);
    vec3 wheel = vec3(trainWheelOffset(p.xy), abs(p.z) - .38);
    trainUnion(hit, trainCylinder(wheel, WHEEL_RADIUS, .105), 6);
    trainUnion(hit, trainCylinder(wheel - vec3(0, 0, .104), .158, .019), 7);
    trainUnion(hit, trainCylinder(wheel - vec3(0, 0, .123), .052, .015), 6);
    if (hasCab) {
        vec3 lamp = p - vec3(-2.43, .78, .13);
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
    // Query the nearest coupler, bounded to the nine gaps.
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
        float angle = atan(hub.y, hub.x + .00001) - TRAIN_SPEED * time / WHEEL_RADIUS;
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

// Direction from the surface toward the sun. Positive Z puts it
// on the camera side of the train, with X/Y placing it upper left.
const vec3 TRAIN_SUN = vec3(-.48, .76, .68);
const float SHADOW_POLE_Z = 4.8; // Behind the preview camera at Z = 3.
const float SHADOW_POLE_HEIGHT = 7.2;

float trainSunVisibility(vec3 p) {
    // Look from the train toward the sun and intersect the line of
    // poles at a fixed world-space Z. This projection also lets the
    // shadow shift across surfaces with different depths.
    float distanceToPoles = (SHADOW_POLE_Z - p.z) / TRAIN_SUN.z;
    vec2 projected = p.xy + distanceToPoles * TRAIN_SUN.xy;
    float pole1 = abs(projected.x + 7.0) - .24;
    float pole2 = abs(projected.x + 3.0) - .18;
    float pole3 = abs(projected.x - 1.2) - .22;
    float horizontalEdge = min(pole1, min(pole2, pole3));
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

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    float shotTime = mod(iTime, TRAIN_DURATION);
    vec2 screen = (fragCoord - .5 * iResolution) * (16.0 / 9.0) / iResolution.x;
    // Orthographic side elevation: screen X/Y are world X/Y.
    vec3 direction = vec3(0.0, 0.0, -1.0);
    vec3 origin = vec3(6.55 * screen.x, 1.05 + 6.55 * screen.y, 3.0);
    vec3 backdrop = mix(vec3(.68, .73, .72), vec3(.91, .91, .85),
                        smoothstep(-.5, .5, screen.y));
    float distance;
    TrainHit hit = traceTrain(origin, direction, shotTime, true, distance);
    vec3 color = backdrop;
    if (hit.material == 3) {
        vec3 p = origin + distance * direction;
        vec3 normal = trainNormal(p, shotTime);
        vec3 inside = p + direction * .004;
        float throughDistance;
        TrainHit through = traceTrain(inside, direction, shotTime, false, throughDistance);
        if (through.material >= 0) {
            color = shadeTrain(through.material, inside + direction * throughDistance,
                               direction, shotTime, false);
        }
        float fresnel = .065 + .5 * pow(1.0 - abs(dot(normal, direction)), 5.0);
        float localX = p.x - trainPosition(shotTime);
        float streak = 1.0 - smoothstep(.016, .056,
                         abs(fract(localX * 1.13 - p.y * .63) - .51));
        float sun = trainSunVisibility(p);
        vec3 transmitted = color * trainAlbedo(3, p, shotTime) * mix(.82, 1.0, sun);
        float glassReflection = fresnel + .25 * streak * sun;
        color = mix(transmitted, vec3(.86, .93, .99), glassReflection);
    } else if (hit.material >= 0) {
        color = shadeTrain(hit.material, origin + distance * direction, direction, shotTime, true);
    }
    fragColor = vec4(pow(clamp(color, 0.0, 1.0), vec3(1.0 / 2.2)), 1);
}

void main() {
    mainImage(gl_FragColor, gl_FragCoord.xy);
}
