# Technical Explanation: The Blue Voyage

## Train

## Ocean
- 

## Sky + Clouds
The clouds reuse the volumetric rendering from Assignment 3A, with a few changes. 
- We use front-to-back accumulation in renderClouds(). 
- We loop with: segT = exp(-sigma * dt), color += T * (1 - segT), T *= segT
