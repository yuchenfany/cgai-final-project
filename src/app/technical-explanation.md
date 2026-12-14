# The Blue Voyage
Yuchen Fan, Hao Wu
CS 8803

## Image Overview
The theme of the final project was "Dream Worlds", so we immediately thought of the movie Spirited Away, a 2001 Japanese animated film about Chihiro, a girl who enters the spirit world to rescue her parents. For our image, we tried to replicate one of the train scenes from Spirited Away, where a train enters and drives along the waves, taking Chihiro from the Spirit World to Swamp Bottom. We really enjoyed this image since it captured the magic of the film, subverting an ordinary scene of a train driving along tracks by changing the surface to water.  

## Technical Implementation
The scene is rendered through a GLSL fragment shader, consisting of the train, ocean, and sky. 

[Train details here]

We implemented the ocean by using a flat plane, and creating layered sine waves plus noise. It is shaded with a distance-based colour gradient and a reflection ray that samples the sky, clouds, and train. Wheel interaction is shown through noise-driven surface foam and spray droplets that follow closed-form ballistic arcs and relaunch in a loop. 

For the sky and clouds, we use volumetric ray tracing adapted from Assignment 3A: a ray–box intersection bounds a slab of texture-based 3D noise density, a short light march toward the sun shades each sample, and front-to-back accumulation with blue-noise jitter composites the result over the sky gradient. 


## Contributions
We highlight each team member's contributions below: 
1. Yuchen: Implemented the background, consisting of the ocean, sky, and clouds. I also worked on the wheel interaction between the train's wheels and the ocean, consisting of the spray droplets. 

We both contributed equally to the project planning and technical explanation. 