shader_type canvas_item;
// オンライン公開の演出の地球（試作 cassette_world_1221/pages/p15.js の globe と同じ式、1 ドット = 1 マス）。
// 四角の大きさ = (半径 + 2) * 2 ドット。陸は 18×9 の値の表（gn）をなめらかにつないで作り、rot で回す。
uniform float rot = 0.0;
uniform float radius = 44.0;
uniform float gn[162];

float q(int i, int j) {
	int ii = ((i % 18) + 18) % 18;
	return gn[j * 18 + ii];
}

float s3(float x) {
	return x * x * (3.0 - 2.0 * x);
}

bool land_at(float lon, float lat) {
	float u = fract(lon / (2.0 * PI)) * 18.0;
	float v = (lat / PI + 0.5) * 8.0;
	int i0 = int(floor(u));
	int j0 = clamp(int(floor(v)), 0, 7);
	float fu = u - float(i0);
	float fv = clamp(v - float(j0), 0.0, 1.0);
	float a = q(i0, j0) * (1.0 - s3(fu)) + q(i0 + 1, j0) * s3(fu);
	float b = q(i0, j0 + 1) * (1.0 - s3(fu)) + q(i0 + 1, j0 + 1) * s3(fu);
	return (a * (1.0 - s3(fv)) + b * s3(fv)) - 0.12 * abs(lat) > 0.5;
}

void fragment() {
	float span = (radius + 2.0) * 2.0;
	vec2 d = floor(UV * span) - vec2(radius + 2.0);
	float dist = length(d + 0.5);
	if (dist > radius + 1.0) {
		COLOR = vec4(0.0);
	} else if (dist > radius) {
		COLOR = vec4(143.0 / 255.0, 208.0 / 255.0, 1.0, 0.55);
	} else {
		vec2 n = (d + 0.5) / radius;
		float nz = sqrt(max(0.0, 1.0 - dot(n, n)));
		float lon = atan(n.x, nz) + rot;
		float lat = asin(clamp(n.y, -1.0, 1.0));
		float l = -0.45 * n.x - 0.55 * n.y + 0.7 * nz;
		bool land = land_at(lon, lat);
		vec3 c;
		if (dist > radius - 1.0) {
			c = land ? vec3(0.141, 0.314, 0.165) : vec3(0.071, 0.192, 0.345);
		} else if (l > 0.62) {
			c = land ? vec3(0.478, 0.722, 0.369) : vec3(0.231, 0.502, 0.769);
		} else if (l > 0.18) {
			c = land ? vec3(0.310, 0.573, 0.267) : vec3(0.137, 0.369, 0.620);
		} else {
			c = land ? vec3(0.208, 0.420, 0.200) : vec3(0.090, 0.247, 0.439);
		}
		COLOR = vec4(c, 1.0);
	}
}
