# Technical Explanation: The Blue Voyage

## Train

## Ocean
- 

## Sky + Clouds
The clouds reuse the volumetric rendering from Assignment 3A, with a few changes. 
- We use front-to-back accumulation in renderClouds(). 
- We loop with: segT = exp(-sigma * dt), color += T * (1 - segT), T *= segT


- **Volume.** A horizontal slab between `CLOUD_BASE` and `CLOUD_TOP`. `intersectAABB` (A3A Step 1) gives the interval `[tNear, tFar]` where the ray is inside the slab, capped at `CLOUD_MAX_DIST`.
- **Density (`cloudDensity`).** Fractal 3D value noise, compared against a threshold that rises with height. Low in the slab little noise is needed to form cloud, so bases are wide and flat; higher up only the noise peaks pass, so tops are narrower and billowy. `CLOUD_COVER` shifts the threshold and controls how much sky is covered. The noise drifts along x over time as wind.
- **Lighting (`cloudLightmarch`).** From each sample, a short march toward the sun adds up the density in the way and converts it to transmittance with `exp(-k * sum)`. Samples with clear sky above them are bright; samples buried under cloud are shaded. The color is a blend between a cream lit tone and a grey-mauve shadow tone.
- **Accumulation (`renderClouds`).** Front-to-back compositing (A3A Step 2). For each sample with extinction `sigma` and step `dt`: `segT = exp(-sigma * dt)`, `color += T * (1 - segT) * rgb`, `T *= segT`. The loop stops early once `T` is nearly zero. The result is composited over the sky gradient as `sky * T + color`.
- **Jitter.** Sample positions are offset by a per-pixel random value, which turns the banding from evenly spaced steps into fine noise.
- **Reflections.** The water reflects the same cloud volume, using a cheaper path: 12 samples instead of 48, three noise octaves instead of four, and lighting by height instead of a light march.


## Scene setup

- **Camera.** A pinhole camera at `CAM_POS`, pitched down by `CAM_PITCH`, with focal length `CAM_FOCAL`. It sits low and far back so the horizon lands high in the frame, as in the film shot. The camera does not move.
- **Units.** The ocean is built in world units. The train is modelled at a smaller size, so train functions work in "model units" (world / `TRAIN_SCALE`). The section "train in the ocean scene" converts between the two.
- **Order per pixel.** (1) Trace the train. (2) If the train is missed and the ray points down, shade the water where the ray meets the plane y = 0. (3) Otherwise shade the sky and clouds. (4) Lay the spray droplets on top.

## Train (SDF + ray marching)

The train is a signed distance function built from rounded boxes and cylinders combined with unions and subtractions, and it is rendered by sphere tracing (from Assignment 2A). Each surface carries a material id that selects its color. Windows are traced twice: once to hit the glass, then again without the glass to see the passengers inside.

To place it in the ocean scene:

- `trainPosition(time)` moves the train toward -x and wraps it with `mod`, so it enters on the right, leaves on the left and repeats. `TRAIN_TRAVEL` is computed from the car count so the loop restarts only after the last car has left the frame.
- `trainBounds` tests the ray against one box around the whole train first. Rays that miss the box skip the expensive SDF march. This matters most for the water, where every pixel sends a reflection ray.
- `trainPixel` shades what the camera sees. `trainReflection` is the lighter version used for the mirror image in the water.

## Ocean

The water is the plane y = 0, intersected analytically. Its shape comes from a height function that is only used to tilt the surface normal; the plane itself stays flat, which is enough for calm water and much cheaper than marching a displaced surface.

- **Wave height (`waveHeight`).** Four sine waves with different frequencies, directions and speeds, plus two layers of fractal noise to break up the regular pattern. The crests run mostly along x, so on screen they read as the long horizontal streaks of the film frame.
- **Normal (`waveNormal`).** Finite differences of the height function. The sample spacing grows with distance and the slope is faded toward the horizon, which stops distant water from shimmering.
- **Wake ripples.** Each wheel set adds a ring wave `sin(k d - w t) * exp(-d)` centered on it and stretched backward, so the water appears to react to the train.
- **Shading (`shadeOcean`).** The base color blends from deeper blue near the camera to turquoise far away. The view ray is reflected about the wave normal and that ray looks up the sky, the clouds and the train. A Fresnel term (Schlick) sets how much reflection is mixed in. The train's reflection is deliberately washed toward pastel and cut by noise bands of open water, to match the hand-painted look of the reference. A sun glint, a soft dark patch under the train, and distance haze finish it.

## Foam and spray

- **Surface foam (`foamMask`).** White water is drawn where the wheels meet the sea and in a streak behind them. Two noise fields drive it: one fixed to the water, so foam stays where it was laid down and fades, and one that rides with the train and streams backward, so the foam at the wheels churns.
- **Spray (`splashSpray`).** Droplets follow ballistic arcs: `pos = emit + v * age - 0.5 g age^2`. Each droplet's launch speed fixes its flight time (`2 v_y / g`), and it is re-launched in a loop with new random values each cycle. A droplet is drawn as a soft disc by measuring how far the view ray passes from its position. A few larger, slower droplets act as clumps of foam.
- **Finding the wheels (`nearBogie`).** The train repeats every `CAR_SPACING`, so the nearest wheel sets to any point are found by arithmetic on the car index instead of looping over every car.

## Volumetric clouds

The clouds reuse the volumetric ray tracing from Assignment 3A. The earlier version was a 2D noise pattern painted onto the sky by view direction; it is now a real 3D density field that rays march through.

- **Volume.** A horizontal slab between `CLOUD_BASE` and `CLOUD_TOP`. `intersectAABB` (A3A Step 1) gives the interval `[tNear, tFar]` where the ray is inside the slab, capped at `CLOUD_MAX_DIST`.
- **Density (`cloudDensity`).** Fractal 3D value noise, compared against a threshold that rises with height. Low in the slab little noise is needed to form cloud, so bases are wide and flat; higher up only the noise peaks pass, so tops are narrower and billowy. `CLOUD_COVER` shifts the threshold and controls how much sky is covered. The noise drifts along x over time as wind.
- **Lighting (`cloudLightmarch`).** From each sample, a short march toward the sun adds up the density in the way and converts it to transmittance with `exp(-k * sum)`. Samples with clear sky above them are bright; samples buried under cloud are shaded. The color is a blend between a cream lit tone and a grey-mauve shadow tone.
- **Accumulation (`renderClouds`).** Front-to-back compositing (A3A Step 2). For each sample with extinction `sigma` and step `dt`: `segT = exp(-sigma * dt)`, `color += T * (1 - segT) * rgb`, `T *= segT`. The loop stops early once `T` is nearly zero. The result is composited over the sky gradient as `sky * T + color`.
- **Jitter.** Sample positions are offset by a per-pixel random value, which turns the banding from evenly spaced steps into fine noise.
- **Reflections.** The water reflects the same cloud volume, using a cheaper path: 12 samples instead of 48, three noise octaves instead of four, and lighting by height instead of a light march.

Differences from A3A: the noise is procedural (hash based) where A3A read noise and blue-noise textures, so the shader needs no external files; the volume is an unbounded slab, not a 2 x 2 x 2 box; and the output is display color with no tone mapping, to stay consistent with the flat, painted palette of the rest of the scene.

## Course techniques used

| Technique | Where |
|---|---|
| SDFs and Boolean operations | Train model |
| Ray marching (sphere tracing) | Train, train reflection |
| Volumetric rendering | Clouds (ray-box intersection, light march, front-to-back accumulation) |
| Procedural noise and wave functions | Ocean surface, foam, cloud density |
| Reflection and Fresnel | Ocean shading, window glass |
| Particles / simple physics | Spray droplets on ballistic arcs |
