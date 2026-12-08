# cgai-final-project

## Brainstorming
Try to create this [scene](https://vimeo.com/373831201)(timestamp: 0:02) from Spirited Away. 

## 1. Project Overview

**Working title:** The Blue Voyage

**Track:** Creative Expression

### Concept

Create a dreamy, cinematic 3D scene depicting an old-fashioned passenger train traveling across an expansive blue ocean.

The scene captures a sense of quiet solitude, nostalgia, and wonder. The train glides across the water, surrounded by gentle waves, atmospheric mist, and a seemingly infinite blue horizon.

Rather than recreating the original movie scene exactly, the goal is to reinterpret its visual atmosphere through procedural graphics and physically inspired rendering techniques.

The final output will be a single, carefully composed cinematic render emphasizing the contrast between the solid mechanical train and the fluid, reflective ocean.

## 2. Artistic Direction

### Visual Style

- Dreamlike, whimsical, and atmospheric.
- Inspired by Studio Ghibli's environmental storytelling.
- Soft lighting and atmospheric perspective.
- Predominantly blue and cyan color palette.
- Warm yellow light emanating from train windows to contrast with the cool surroundings.
- Stylized geometry with a balance between simplicity and detail.

### Color Palette

| Element | Color direction |
|---|---|
| Ocean | Deep blue, cobalt, turquoise |
| Sky | Pale blue, muted cyan |
| Train | Dark navy, charcoal, muted teal |
| Train windows | Warm yellow / amber |
| Atmosphere | Blue-gray mist |
| Highlights | Soft white / cyan |

### Mood

The intended mood is peaceful, surreal, and slightly melancholic: a journey through an endless ocean, where the destination is unknown.

## 3. Scene Composition

### Main Subject: The Train

The train should be the focal point and occupy a significant portion of the image.

Potential details:
- Vintage locomotive or passenger train.
- Multiple connected passenger carriages.
- Rounded front and roof geometry.
- Repeated windows with warm interior lighting.
- Wheels and mechanical components.
- Subtle reflections on the train's exterior.

### Environment: Endless Ocean

The train travels directly across the water, creating an unusual and surreal environment.

Potential details:
- Large ocean surface extending to the horizon.
- Layered procedural waves.
- Reflections of the train and sky.
- Ripples and disturbances beneath the train.
- Subtle foam and water highlights.

### Atmosphere

- Soft fog surrounding the horizon.
- Atmospheric depth and distant haze.
- Subtle volumetric light scattering.
- Floating particles or water droplets.
- Gentle gradients in the sky.

### Camera and Composition

Initial preferred direction:
- Low-angle, three-quarter view.
- Camera positioned close to the water surface.
- Train viewed from the front and side.
- Ocean visible prominently in the foreground.
- Horizon placed relatively high or in the upper-middle portion of the image.
- Train reflections visible beneath the locomotive.

The composition should emphasize the scale of the ocean and the movement of the train.

## 4. Graphics Techniques

The project should demonstrate multiple computer graphics concepts from the course.

### A. Signed Distance Functions (SDFs) / Implicit Surfaces

Use SDFs to procedurally construct the train.

Potential implementation:
- Rounded boxes for train body and carriages.
- Cylinders for wheels.
- Repeated geometric structures for windows.
- Smooth unions for connecting geometric components.
- Boolean operations for details and cutouts.

Potential extension:
- Create stylized clouds and distant environmental objects using SDFs.

### B. Ray Marching

Use ray marching to render implicit geometry.

Potential implementation:
- Ray marching against the train's SDF representation.
- Surface normals computed using finite differences.
- Lighting and shading based on surface normals.
- Soft shadows and ambient occlusion.

### C. Procedural Ocean Surface

Create an ocean using a combination of mathematical wave functions.

Potential implementation:
- Multiple sine waves with different frequencies, amplitudes, and directions.
- Procedural noise to introduce irregularity.
- Time-dependent wave displacement if animation is implemented.
- Surface normals derived from the wave function.

Potential extension:
- Water ripples generated around the train.
- More detailed wave interactions using localized disturbances.

### D. Reflections and Lighting

The ocean should visually reflect the train and the surrounding environment.

Potential implementation:
- Approximate reflective water shading.
- Fresnel-based reflection effects.
- Specular highlights.
- Sky and train reflections.
- Warm emissive lighting from passenger windows.

### E. Volumetric Rendering

Introduce atmospheric depth using volumetric effects.

Potential implementation:
- Height-dependent fog.
- Distance-based atmospheric attenuation.
- Volumetric light scattering.
- Soft mist surrounding the horizon.

### F. Physics and Particle Effects

Potential optional enhancements:
- Floating particles and water droplets.
- Water ripple propagation.
- Particle movement influenced by wind.
- Train movement along a predefined path.
- Procedural wave disturbances around the train.

## 5. Proposed Technical Architecture

The implementation will likely build upon the ray marching / SDF foundations from the course assignments.

| Component | Proposed technique |
|---|---|
| Train geometry | SDFs / implicit surfaces |
| Train rendering | Ray marching |
| Ocean | Procedural wave functions |
| Ocean shading | Normals, Fresnel, specular lighting |
| Reflections | Approximate environment reflections |
| Atmosphere | Volumetric rendering / fog |
| Lighting | Directional and emissive lighting |
| Particles | Procedural particle system |
| Animation (optional) | Time-dependent geometry and physics |

The exact division between ray-marched geometry and rasterized or analytically rendered elements will depend on implementation complexity and performance.

## 6. Implementation Plan

### Phase 1: Basic Scene and Composition
- [ ] Establish camera position and viewing direction.
- [ ] Create the basic ocean surface.
- [ ] Implement a simple train using geometric primitives.
- [ ] Establish the train's proportions and overall composition.
- [ ] Implement basic lighting.

**Goal:** A recognizable train traveling over a blue ocean.

### Phase 2: SDF Train Modeling
- [ ] Implement train body using SDF primitives.
- [ ] Add front locomotive geometry.
- [ ] Add passenger carriages.
- [ ] Add windows and wheels.
- [ ] Implement smooth unions and geometric details.
- [ ] Add surface normals and shading.

**Goal:** A visually recognizable and sufficiently detailed train.

### Phase 3: Ocean and Water Rendering
- [ ] Implement layered procedural waves.
- [ ] Add water surface normals.
- [ ] Implement specular highlights.
- [ ] Add reflections of the train.
- [ ] Add localized ripples beneath the train.

**Goal:** An immersive ocean with visible interaction between the train and water.

### Phase 4: Atmosphere and Visual Effects
- [ ] Implement distance-based fog.
- [ ] Add volumetric atmospheric effects.
- [ ] Add warm emissive train windows.
- [ ] Add floating particles.
- [ ] Improve lighting and color grading.

**Goal:** Establish the dreamy, cinematic atmosphere.

### Phase 5: Final Rendering and Polish
- [ ] Refine camera composition.
- [ ] Tune ocean and sky colors.
- [ ] Improve train geometry and materials.
- [ ] Tune reflections and lighting.
- [ ] Optimize ray marching performance.
- [ ] Render the final image at the highest practical resolution.

**Goal:** Produce one visually polished final render.

## 7. Scope and Prioritization

### Must Have
- Recognizable train modeled with SDFs.
- Procedural blue ocean.
- Train positioned above the ocean.
- Lighting and shading.
- Carefully composed final image.

### Should Have
- Reflections of the train on the water.
- Multiple connected train carriages.
- Procedural waves and ripples.
- Atmospheric fog.
- Emissive windows.

### Nice to Have
- Volumetric light scattering.
- Particle effects.
- More sophisticated wave interactions.
- Animated train movement.
- Additional environmental details such as distant islands, clouds, or birds.

## 8. Key Challenges and Open Questions

1. **Train geometry:** How much detail can be represented efficiently with SDFs and ray marching?
2. **Water reflections:** How can the train's reflection be approximated without significantly increasing rendering cost?
3. **Water interaction:** How can the water surface appear to react to the train?
4. **Volumetric rendering:** How can atmospheric fog add depth without obscuring the train?
5. **Visual composition:** How can the scene feel expansive while keeping the train as the focal point?
6. **Performance:** How can the scene combine multiple rendering techniques while maintaining reasonable ray marching performance?
