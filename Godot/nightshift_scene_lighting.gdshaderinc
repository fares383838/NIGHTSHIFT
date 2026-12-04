// 0 by day, smooth civil twilight fade, 1 at night. Runtime owns the time.
global uniform float nightshift_night_lights;

float decorative_lighting() {
    return clamp(nightshift_night_lights, 0.0, 1.0);
}

// Cheap static lamp pool. Coordinates and spacing stay in the route's metres.
float lamp_falloff(vec2 offset_m, vec2 radius_m) {
    vec2 d = offset_m / radius_m;
    float falloff = max(1.0 - dot(d, d), 0.0);
    return falloff * falloff;
}
