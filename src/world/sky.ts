import * as T from 'three'
import type { Stage } from './stage.ts'

// Paint the zenith at infinity so the sky follows the view even with a
// relatively close far plane on smaller GPUs.
export function makeSky(scene: T.Scene, stage: Stage, racing: boolean) {
  const { root, box, rand } = stage
  const hemi = new T.HemisphereLight(0xfffcff, 0xccddff, 1.86)
  const sun = new T.DirectionalLight(0xfff0cc, 2.45)
  const positionSun = (z: number) => {
    sun.position.set(-29, 48, z + 24)
    sun.target.position.z = z
    sun.target.updateMatrixWorld()
    sun.updateMatrixWorld()
  }
  positionSun(0)
  sun.castShadow = true
  const size = racing ? 22 : 32
  sun.shadow.mapSize.set(2048, 2048)
  Object.assign(sun.shadow.camera, { left: -size, right: size, top: size, bottom: -size, near: 15, far: 110 })
  sun.shadow.camera.updateProjectionMatrix()
  sun.shadow.bias = -0.00028
  sun.shadow.normalBias = 0.036
  sun.shadow.radius = 1.8
  root.add(hemi, sun.target, sun)

  const sky = new T.Mesh(
    new T.BoxGeometry(),
    new T.ShaderMaterial({
      side: T.BackSide,
      depthWrite: false,
      vertexShader: `
      varying vec3 ray;
      void main() {
        ray = position;
        vec4 p = projectionMatrix * vec4(mat3(viewMatrix) * position, 1.0);
        gl_Position = p.xyww;
      }
    `,
      fragmentShader: `
      varying vec3 ray;
      void main() {
        vec3 dir = normalize(ray);
        float y = dir.y;
        vec3 sea = mix(vec3(0.06,0.42,1.0), vec3(0.78,0.96,1.0),smoothstep(-0.88,-0.05,y));
        vec3 blue = mix(vec3(0.025,0.52,1.0),vec3(0.005,0.14,0.72),smoothstep(0.1,0.82,y));
        vec3 sky = mix(sea,blue,smoothstep(-0.18,0.205,y));
        float sun = max(dot(dir,normalize(vec3(-0.65,0.55,0.52))), 0.0);
        sky += vec3(0.85,0.64,0.32)*(pow(sun,15.0)*0.45+pow(sun,130.0)+step(0.997,sun));
        gl_FragColor = vec4(sky, 1.0);
        #include <colorspace_fragment>
      }
    `,
    }),
  )
  sky.frustumCulled = false
  sky.renderOrder = 20
  root.add(sky)
  const oldFog = scene.fog
  scene.fog = new T.FogExp2(0xbde9ff, 0.0138)
  const oldBefore = scene.onBeforeRender
  scene.onBeforeRender = function (...args) {
    oldBefore.call(this, ...args)
    if (racing) positionSun(args[2].position.z - 10)
  }

  // Clouds below the islands alternate with little wisps above the horizon.
  for (let i = 0; i < (racing ? 112 : 68); i++) {
    const a = i * 2.4
    const radius = 37 + rand() * 54
    const x = Math.cos(a) * radius
    const z = Math.sin(a) * radius - (racing ? rand() * 150 : 0)
    const high = i % 2 && Math.abs(x) > 23
    const y = high ? 8 + rand() * 24 : -24 - rand() * 20
    const s = 0.6 + rand()
    box(x, y, z, 24 * s, 1.5 * s, 8 * s, 0xf6ffff, 'clouds')
    for (let j = 0; j < 4; j++) {
      box(
        x + (j - 1.5) * 4 * s,
        y + 0.3,
        z + rand(),
        (4 + rand() * 6) * s,
        (2 + rand() * 5) * s,
        (5 + rand() * 7) * s,
        0xffffff,
        'clouds',
      )
    }
  }

  return function dispose() {
    scene.onBeforeRender = oldBefore
    scene.fog = oldFog
    sky.geometry.dispose()
    sky.material.dispose()
    sun.shadow.dispose()
    hemi.dispose()
    sun.dispose()
  }
}
