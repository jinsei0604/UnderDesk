shader_type canvas_item;
render_mode unshaded;
// 「挑戦」を押した時の大きな地球（承認された動画「1_挑戦を押した時」）。公開の演出（rbm_publish_globe.gdshader）と同じ陸の表・同じ色の段を、近くから見た形。
// 海岸線は細かい2つ目の表で少しぎざぎざにし、縁に空気の光、左上から光。四角の大きさ = (半径 + 14) * 2 ドット。
uniform float rot = 0.0;
uniform float radius = 230.0;
uniform float gn[162];
uniform float tilt = -1.12;

float q(int i, int j) {
	int ii = ((i % 18) + 18) % 18;
	return gn[clamp(j, 0, 8) * 18 + ii];
}

float s3(float x) {
	return x * x * (3.0 - 2.0 * x);
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float height(float lon, float lat) {
	float u = fract(lon / (2.0 * PI)) * 18.0;
	float v = (lat / PI + 0.5) * 8.0;
	int i0 = int(floor(u));
	int j0 = clamp(int(floor(v)), 0, 7);
	float fu = u - float(i0);
	float fv = clamp(v - float(j0), 0.0, 1.0);
	float a = q(i0, j0) * (1.0 - s3(fu)) + q(i0 + 1, j0) * s3(fu);
	float b = q(i0, j0 + 1) * (1.0 - s3(fu)) + q(i0 + 1, j0 + 1) * s3(fu);
	return a * (1.0 - s3(fv)) + b * s3(fv);
}

void fragment() {
	float span = (radius + 14.0) * 2.0;
	vec2 d = floor(UV * span) - vec2(radius + 14.0);
	float dist = length(d + 0.5);
	if (dist > radius) {
		float g = (dist - radius) / 13.0; // 空気の光（4段）
		float a = g < 0.08 ? 0.85 : (g < 0.26 ? 0.42 : (g < 0.52 ? 0.22 : (g < 0.95 ? 0.09 : 0.0)));
		COLOR = vec4(vec3(143.0, 208.0, 255.0) / 255.0, a);
	} else {
		vec2 n = (d + 0.5) / radius;
		float nz = sqrt(max(0.0, 1.0 - dot(n, n)));
		float ct = cos(tilt);
		float st = sin(tilt);
		vec3 w = vec3(n.x, n.y * ct - nz * st, n.y * st + nz * ct);
		float lon = atan(w.x, w.z) + rot;
		float lat = asin(clamp(w.y, -1.0, 1.0));
		vec2 fp = vec2(lon * cos(lat), lat);
		float e = height(lon, lat) + 0.20 * (n2(fp * 9.0 + 3.0) - 0.5) + 0.12 * (n2(fp * 23.0) - 0.5) + 0.06 * (n2(fp * 60.0) - 0.5);
		float h = e - 0.06 * abs(lat);
		float l = -0.72 * n.x - 0.62 * n.y + 0.10 * nz;
		int k = l > 0.80 ? 2 : (l > 0.42 ? 1 : 0);
		vec3 c;
		if (h > 0.50) {
			c = k == 2 ? vec3(0.478, 0.722, 0.369) : (k == 1 ? vec3(0.310, 0.573, 0.267) : vec3(0.208, 0.420, 0.200));
			if (h > 0.66) {
				c = k == 2 ? vec3(0.80, 0.74, 0.47) : (k == 1 ? vec3(0.62, 0.55, 0.33) : vec3(0.40, 0.37, 0.24));
			}
			if (h < 0.525) {
				c *= 0.80;
			}
		} else {
			c = k == 2 ? vec3(0.231, 0.502, 0.769) : (k == 1 ? vec3(0.137, 0.369, 0.620) : vec3(0.090, 0.247, 0.439));
			if (h > 0.44) {
				c = mix(c, vec3(0.35, 0.66, 0.86), 0.45);
			}
		}
		// 雲
		float cl = n2(vec2(lon * 3.2 + rot * 1.5, lat * 7.0)) * 0.65 + n2(vec2(lon * 9.0 + rot * 2.0, lat * 17.0)) * 0.35;
		if (cl > 0.66) {
			c = mix(c, vec3(0.93, 0.96, 1.0), k == 2 ? 0.88 : (k == 1 ? 0.60 : 0.34));
		} else if (cl > 0.62) {
			c = mix(c, vec3(0.80, 0.87, 0.96), k == 0 ? 0.14 : 0.30);
		}
		float rim = radius - dist;
		if (rim < 2.0) {
			c = vec3(0.60, 0.86, 1.0);
		} else if (rim < 6.0) {
			c = mix(c, vec3(0.50, 0.78, 1.0), 0.45);
		} else if (rim < 13.0) {
			c = mix(c, vec3(0.45, 0.72, 1.0), 0.20);
		}
		COLOR = vec4(c, 1.0);
	}
}
