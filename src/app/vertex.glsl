//// full-screen quad: the 1x1 plane is stretched to cover clip space,
//// so the shader always fills the canvas regardless of the three.js camera
varying vec2 vUv;

void main() {
  vUv = uv;
  gl_Position = vec4(position.xy * 2.0, 0.0, 1.0);
}
