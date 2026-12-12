'use client';

import { Suspense, useRef } from 'react';
import { Canvas, useFrame, useLoader } from '@react-three/fiber';
import * as THREE from 'three';

import vertexShader from './vertex.glsl';
import fragmentShader from './fragment.glsl';

//// noise textures used by the volumetric clouds (same images as Assignment 3A, stored locally)
const NOISE_TEXTURE_URL = '/noise/noise2.png';
const BLUE_NOISE_TEXTURE_URL = '/noise/blue-noise.png';

const Scene = () => {
  const [noiseTexture, blueNoiseTexture] = useLoader(THREE.TextureLoader, [
    NOISE_TEXTURE_URL,
    BLUE_NOISE_TEXTURE_URL,
  ]);
  for (const texture of [noiseTexture, blueNoiseTexture]) {
    texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
    texture.minFilter = THREE.NearestMipmapLinearFilter;
    texture.magFilter = THREE.LinearFilter;
    texture.needsUpdate = true;
  }

  //// add ?t=5.3 to the URL to start the animation at that time (handy for picking a still)
  const startTime = Number(new URLSearchParams(window.location.search).get('t')) || 0;
  const uniforms = useRef({
    iTime: { value: startTime },
    iResolution: { value: new THREE.Vector2(1, 1) },
    iFrame: { value: 0 },
    uNoise: { value: noiseTexture },
    uBlueNoise: { value: blueNoiseTexture },
  }).current;

  useFrame((state, delta) => {
    uniforms.iTime.value += delta;
    uniforms.iFrame.value += 1;
    //// actual framebuffer size in pixels, so gl_FragCoord maps correctly
    state.gl.getDrawingBufferSize(uniforms.iResolution.value);
  });

  return (
    <mesh frustumCulled={false}>
      <planeGeometry args={[1, 1]} />
      <shaderMaterial
        fragmentShader={fragmentShader}
        vertexShader={vertexShader}
        uniforms={uniforms}
        depthTest={false}
      />
    </mesh>
  );
};

export default function Page() {
  return (
    <Canvas
      orthographic
      camera={{ position: [0, 0, 6] }}
      style={{ position: 'fixed', top: 0, left: 0, width: '100vw', height: '100vh' }}
    >
      <Suspense fallback={null}>
        <Scene />
      </Suspense>
    </Canvas>
  );
}
