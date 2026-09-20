'use client';

import { useRef, useMemo } from 'react';
import { Canvas, useFrame } from '@react-three/fiber';
import { Float, MeshDistortMaterial, Stars } from '@react-three/drei';
import * as THREE from 'three';
import { usePrefersReducedMotion } from '@/hooks/usePrefersReducedMotion';

function GoldKnot({ mouse }: { mouse: React.MutableRefObject<{ x: number; y: number }> }) {
  const meshRef = useRef<THREE.Group>(null);

  useFrame((state) => {
    const mesh = meshRef.current;
    if (!mesh) return;
    const t = state.clock.elapsedTime;
    mesh.rotation.x = t * 0.12 + mouse.current.y * 0.4;
    mesh.rotation.y = t * 0.18 + mouse.current.x * 0.5;
    mesh.position.x = mouse.current.x * 0.6;
    mesh.position.y = mouse.current.y * 0.4;
  });

  return (
    <Float speed={1.2} rotationIntensity={0.3} floatIntensity={0.5}>
      <group ref={meshRef}>
        <mesh>
          <torusKnotGeometry args={[1.4, 0.38, 180, 24]} />
          <MeshDistortMaterial
            color="#d4a017"
            metalness={0.85}
            roughness={0.18}
            distort={0.25}
            speed={1.8}
            emissive="#f5e6b8"
            emissiveIntensity={0.08}
          />
        </mesh>
      </group>
    </Float>
  );
}

function ParticleField() {
  const ref = useRef<THREE.Group>(null);
  const count = 80;

  const positions = useMemo(() => {
    const arr = new Float32Array(count * 3);
    for (let i = 0; i < count; i++) {
      arr[i * 3] = (Math.random() - 0.5) * 14;
      arr[i * 3 + 1] = (Math.random() - 0.5) * 10;
      arr[i * 3 + 2] = (Math.random() - 0.5) * 8;
    }
    return arr;
  }, []);

  useFrame((state) => {
    if (!ref.current) return;
    ref.current.rotation.y = state.clock.elapsedTime * 0.02;
  });

  return (
    <group ref={ref}>
      <points>
        <bufferGeometry>
          <bufferAttribute attach="attributes-position" count={count} array={positions} itemSize={3} />
        </bufferGeometry>
        <pointsMaterial size={0.04} color="#d4a017" transparent opacity={0.35} sizeAttenuation />
      </points>
    </group>
  );
}

function SceneContent({ mouse }: { mouse: React.MutableRefObject<{ x: number; y: number }> }) {
  return (
    <>
      <ambientLight intensity={0.85} />
      <directionalLight position={[5, 5, 5]} intensity={1.4} color="#ffffff" />
      <pointLight position={[-4, 2, 3]} intensity={0.6} color="#d4a017" />
      <Stars radius={80} depth={40} count={400} factor={2} saturation={0} fade speed={0.3} />
      <ParticleField />
      <GoldKnot mouse={mouse} />
    </>
  );
}

export function WebGLSceneInner() {
  const mouse = useRef({ x: 0, y: 0 });
  const reduced = usePrefersReducedMotion();

  if (reduced) {
    return (
      <div
        className="absolute inset-0"
        style={{
          background:
            'radial-gradient(ellipse 80% 60% at 65% 40%, rgba(212,160,23,0.08) 0%, transparent 60%), #faf9f7',
        }}
      />
    );
  }

  return (
    <div
      className="absolute inset-0"
      onPointerMove={(e) => {
        const rect = e.currentTarget.getBoundingClientRect();
        mouse.current.x = ((e.clientX - rect.left) / rect.width - 0.5) * 2;
        mouse.current.y = -((e.clientY - rect.top) / rect.height - 0.5) * 2;
      }}
    >
      <Canvas camera={{ position: [0, 0, 6], fov: 45 }} dpr={[1, 1.5]} gl={{ antialias: true, alpha: true }}>
        <SceneContent mouse={mouse} />
      </Canvas>
      <div className="pointer-events-none absolute inset-0 bg-gradient-to-b from-page/20 via-transparent to-page" />
      <div className="pointer-events-none absolute inset-0 bg-gradient-to-r from-page/70 via-transparent to-transparent" />
    </div>
  );
}
