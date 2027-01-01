	vec4 s = spot[int(COLOR.r * 255.0 + 0.5)];
	kind = COLOR.g; own = COLOR.b; seed = UV2;
	here = s.w * (kind < 0.75 ? 1.0 - overcast : 1.0);    // no beam of the sun, nor the dust in it, under a closed sky
	if (s.z < 900.0) { here *= smoothstep(s.z, 2.5, distance(FEET.xz, s.xy)); }
	else if (s.z > 1999.5) { here *= 1.0 - gate_gone(FEET, s.z > 2000.5); }
	else if (s.z > 999.5) { vec2 k_ = house_seen(int(floor(s.z - 999.9999)), true); here *= 1.0 - max(house_goes(k_.x), house_near(vec3(s.x, fract(s.z + 0.0001) * 10.0, s.y), CAMERA_POSITION_WORLD, k_.y)); }
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
