#include <metal_stdlib>
using namespace metal;

struct Particle {
    float2 position;
    float2 velocity;
    float4 color;
    float size;
    float seed;
};

struct SimulationUniforms {
    float dt;
    float time;
    float gravity;
    float swirl;
    float turbulence;
    uint count;
    float2 touch;
    float2 secondary;
    float touchStrength;
    uint interacting;
    uint kind;
    uint reset;
};

struct RenderUniforms {
    float2 viewport;
    float time;
    float aspect;
    float hue;
    float bloom;
    float pointScale;
    float isLight;
    float reducedEffects;
    uint kind;
};

struct StarVertex {
    float4 position [[position]];
    float4 color;
    float pointSize [[point_size]];
};

static float hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }

kernel void simulate(device Particle *particles [[buffer(0)]],
                     constant SimulationUniforms &u [[buffer(1)]],
                     uint id [[thread_position_in_grid]]) {
    if (id >= u.count) return;
    device Particle &p = particles[id];
    if (u.reset == 1) {
        float a = hash(float(id) * 1.71 + 0.17);
        float b = hash(float(id) * 4.19 + 3.2);
        float c = hash(float(id) * 8.41 + 8.4);
        float d = hash(float(id) * 11.2 + 1.4);
        float radius = 0.035 + pow(a, 0.69) * 0.98;
        float arm = floor(b * 3.0) * 2.0943951;
        float theta = arm + radius * 6.4 + (c - 0.5) * (u.kind == 2 ? 0.18 : 0.6);
        float2 center = float2(0.0);
        if (u.kind == 1) {
            theta = b * 6.2831853;
            radius = 0.06 + pow(a, 1.2) * 1.1;
            center = float2((c - 0.5) * 0.55, (d - 0.5) * 0.65);
        } else if (u.kind == 2) {
            center = id % 2 == 0 ? float2(-0.4, 0.0) : float2(0.4, 0.0);
            radius *= 0.6;
        } else if (u.kind == 3) {
            radius = 0.66 + (a - 0.5) * 0.2;
            theta = b * 6.2831853;
        }
        p.position = center + float2(cos(theta) * radius, sin(theta) * radius * 1.72);
        float2 tangent = normalize(float2(-p.position.y, p.position.x) + float2(0.0001));
        float velocity = (0.19 + u.gravity * 0.13) / sqrt(radius + 0.16);
        p.velocity = tangent * velocity;
        float3 cyan = float3(0.12, 0.72, 1.0);
        float3 pink = float3(0.9, 0.2, 0.62);
        float3 gold = float3(1.0, 0.72, 0.32);
        float3 color = mix(cyan, pink, smoothstep(0.18, 0.95, d));
        if (c > 0.88) color = mix(color, gold, 0.8);
        color = mix(color, float3(0.88, 0.96, 1.0), pow(1.0 - a, 5.0) * 0.85);
        p.color = float4(color, 0.42 + d * 0.58);
        p.size = 0.85 + pow(c, 5.0) * 3.1;
        p.seed = d * 100.0;
        return;
    }
    float dt = min(u.dt, 0.033);
    float2 position = p.position;
    float2 velocity = p.velocity;
    float r = max(length(position), 0.025);
    float2 radial = -position / r;
    float2 tangent = float2(-radial.y, radial.x);
    float2 acceleration = radial * (u.gravity * 0.17 / (r + 0.09));
    acceleration += tangent * (u.swirl * 0.17 / (r + 0.16));
    float n = sin(position.x * 13.0 + u.time * 0.19 + p.seed) * cos(position.y * 9.0 - u.time * 0.13);
    acceleration += float2(n, sin(n * 3.1 + p.seed)) * u.turbulence * 0.18;
    if (u.kind == 1) acceleration += float2(sin(position.y * 3.0 + u.time * 0.1), cos(position.x * 3.0)) * 0.05;
    if (u.kind == 2) {
        float2 twin = position.x > 0.0 ? float2(-0.4, 0.0) : float2(0.4, 0.0);
        float2 toTwin = twin - position;
        acceleration += toTwin * (0.13 / (dot(toTwin, toTwin) + 0.08));
    }
    if (u.interacting == 1) {
        float2 delta = u.touch - position;
        acceleration += delta * (u.touchStrength * 3.2 / (dot(delta, delta) + 0.025));
    }
    float maxAcceleration = 3.0 + u.touchStrength * 1.5;
    if (length(acceleration) > maxAcceleration) acceleration = normalize(acceleration) * maxAcceleration;
    velocity += acceleration * dt;
    velocity *= exp(-0.16 * dt);
    if (length(velocity) > 1.85) velocity = normalize(velocity) * 1.85;
    position += velocity * dt;
    if (abs(position.x) > 1.3) { position.x = clamp(position.x, -1.3, 1.3); velocity.x *= -0.55; }
    if (abs(position.y) > 2.5) { position.y = clamp(position.y, -2.5, 2.5); velocity.y *= -0.55; }
    p.position = position;
    p.velocity = velocity;
}

vertex StarVertex starVertex(uint id [[vertex_id]],
                             const device Particle *particles [[buffer(0)]],
                             constant RenderUniforms &u [[buffer(1)]]) {
    StarVertex out;
    Particle p = particles[id];
    float2 center = u.kind == 0 ? float2(0.0) : float2(0.0);
    out.position = float4(p.position.x + center.x, p.position.y * u.aspect + 0.08 + center.y, 0.0, 1.0);
    float3 tint = 0.09 * float3(sin(u.hue * 6.283 + 0.0), sin(u.hue * 6.283 + 2.1), sin(u.hue * 6.283 + 4.2));
    out.color = float4(clamp(p.color.rgb + tint, 0.0, 1.0), p.color.a);
    if (u.isLight > 0.5) out.color.rgb = mix(out.color.rgb * float3(0.52, 0.64, 0.95), float3(0.035, 0.09, 0.38), 0.30);
    float shimmer = u.reducedEffects > 0.5 ? 1.0 : (1.0 + sin(u.time * 0.85 + p.seed) * 0.17);
    out.pointSize = clamp(p.size * u.pointScale * shimmer * (0.85 + u.bloom * 0.25), 1.0, 14.0);
    return out;
}

fragment float4 starFragment(StarVertex in [[stage_in]], float2 uv [[point_coord]]) {
    float r = length(uv - 0.5) * 2.0;
    if (r > 1.0) discard_fragment();
    float core = exp(-r * r * 17.0);
    float halo = exp(-r * r * 3.5) * 0.20;
    float alpha = (core + halo) * in.color.a * (1.0 - smoothstep(0.65, 1.0, r));
    return float4(in.color.rgb * alpha * 1.7, alpha * 0.96);
}

struct BackgroundVertex {
    float4 position [[position]];
    float2 uv;
};
vertex BackgroundVertex backgroundVertex(uint id [[vertex_id]]) {
    float2 points[3] = { float2(-1, -1), float2(3, -1), float2(-1, 3) };
    BackgroundVertex out;
    out.position = float4(points[id], 0.0, 1.0);
    out.uv = points[id] * 0.5 + 0.5;
    return out;
}
fragment float4 backgroundFragment(BackgroundVertex in [[stage_in]], constant RenderUniforms &u [[buffer(0)]]) {
    float2 uv = in.uv;
    float3 top = u.isLight > 0.5 ? float3(0.95, 0.975, 1.0) : float3(0.004, 0.009, 0.024);
    float3 bottom = u.isLight > 0.5 ? float3(0.79, 0.87, 0.96) : float3(0.002, 0.004, 0.014);
    float3 color = mix(bottom, top, uv.y);
    float mist = exp(-length((uv - float2(0.35, 0.55)) * float2(2.0, 1.1)) * 4.0);
    float violet = exp(-length((uv - float2(0.9, 0.36)) * float2(2.0, 1.4)) * 4.5);
    float2 p = float2(uv.x * 2.0 - 1.0, (uv.y * 2.0 - 1.0 - 0.08) / max(u.aspect, 0.01));
    float radius = length(p * float2(1.0, 0.58));
    float angle = atan2(p.y * 0.58, p.x);
    float noise = sin(p.x * 5.0 + sin(p.y * 4.0) + u.time * 0.04) * sin(p.y * 6.0 - p.x * 2.0);
    float arms = pow(0.5 + 0.5 * cos((angle - radius * 6.4) * 3.0), 5.0);
    float veil = exp(-radius * 1.8) * (0.28 + arms * 0.72) * (0.82 + noise * 0.18);
    if (u.isLight > 0.5) {
        color += 0.045 * mist * float3(0.15, 0.45, 1.0);
        color += 0.06 * violet * float3(0.7, 0.2, 0.8);
        color = mix(color, float3(0.42, 0.57, 0.82), veil * 0.34);
        color = mix(color, float3(0.76, 0.54, 0.72), violet * veil * 0.17);
    } else {
        color += 0.023 * mist * float3(0.15, 0.45, 1.0);
        color += 0.027 * violet * float3(0.7, 0.2, 0.8);
        color += veil * float3(0.045, 0.075, 0.17);
        color += violet * veil * float3(0.06, 0.013, 0.075);
    }
    return float4(color, 1.0);
}
