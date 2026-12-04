#include "res://nightshift_scene_lighting.gdshaderinc"
#include "res://nightshift_surface_filter.gdshaderinc"

// Independent array layers keep the period seamless at every mip (no atlas
// bleed). Both arrays share the exact same four layers, orientation and scale.
uniform sampler2DArray surface_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray surface_nrh : filter_linear_mipmap_anisotropic, repeat_enable;

const int URBAN_ASPHALT = 0;
const int URBAN_CEMENT = 1;
const int URBAN_TURF = 2;
const int URBAN_STONE = 3;

float urban_repeat(int kind) {
	if (kind == URBAN_ASPHALT) { return 1.80; }
	if (kind == URBAN_CEMENT) { return 2.18; }
	if (kind == URBAN_TURF) { return .86; }
	return 1.96;
}

float urban_gray(vec3 value) {
	return dot(value,vec3(.2126,.7152,.0722));
}

float urban_macro(vec2 p) {
	// Incommensurate orientated patches soften straight repetition in fields
	// much larger than an individual material tile. No extra texture access.
	return sin(dot(p,vec2(.284,.161))+.6*sin(p.y*.171))*sin(dot(p,vec2(-.147,.255)))*.57
		+ .23*sin(dot(p,vec2(.533,-.289))) + .20*sin(dot(p,vec2(.094,.071)));
}

vec2 urban_turf_coordinates(vec2 p) {
	// Full tile still repeats seamlessly, with subtle metre-scale distortion
	// suppressing perception of the fine blade tile without adding blotches.
	return p+vec2(.24*sin(p.y*.322+p.x*.173),.20*sin(p.x*.299-p.y*.193));
}

float urban_footprint(vec2 p) {
	return max(length(dFdx(p)),length(dFdy(p)));
}

vec3 urban_base(vec2 metres, int kind) {
	return texture(surface_albedo, vec3(metres/urban_repeat(kind)+float(kind)*.176,float(kind))).rgb;
}

vec4 urban_surface(vec2 metres, int kind) {
	vec2 from = metres/urban_repeat(kind)+float(kind)*.176;
	// Skip detail sampling beyond its useful projected size. This also keeps
	// baked leaf shadows clean at grazing angles on phones.
	float footprint = urban_footprint(metres);
	if (footprint > .34) {
		return vec4(.5,.5,kind == URBAN_TURF ? .887 : .83,.54);
	}
	vec4 detail = texture(surface_nrh,vec3(from,float(kind)));
	detail.rg = mix(detail.rg,vec2(.5),smoothstep(.085,.34,footprint));
	return detail;
}

// Geometric normals from the final warped triangles, used especially for
// curb faces and the quay vertical wall where authored up vectors are flat.
vec3 urban_face(vec3 view_point, vec3 view_vector) {
	vec3 face=cross(dFdx(view_point),dFdy(view_point));
	face/=max(length(face),.0000001);
	return dot(face,view_vector)<0.0 ? -face : face;
}

vec3 urban_normal(vec3 face, vec3 view_point, vec2 mapped_metres, vec2 xy) {
	vec2 dx=dFdx(mapped_metres);
	vec2 dy=dFdy(mapped_metres);
	float area=dx.x*dy.y-dx.y*dy.x;
	if (abs(area)<.00000002) { return face; }
	vec3 a=dFdx(view_point);
	vec3 b=dFdy(view_point);
	float handed=sign(area);
	vec3 t=normalize(a*dy.y-b*dx.y)*handed;
	vec3 k=normalize(b*dx.x-a*dy.x)*handed;
	return normalize(face+t*xy.x+k*xy.y);
}

float urban_joint(float n, float pitch, float width) {
	// Signed distance in metres. Clamp subpixel coverage rather than widening
	// a 7mm cut into a painted line on distant triangles.
#if CURRENT_RENDERER == RENDERER_MOBILE
	float d=abs(mod(n+pitch*.5,pitch)-pitch*.5);
	float pix=max(fwidth(n),.001);
	float resolved=width/(width+pix*.55);
	return (1.-smoothstep(width*.50,width+pix*.55,d))*resolved;
#else
	// Shift the periodic interval to the centre of its cell, so a joint
	// across a slab seam keeps exactly the same width on both sides.
	return ns_surface_repeat(n+pitch*.5,fwidth(n),pitch,pitch*.5-width,pitch*.5+width);
#endif
}

vec2 urban_cuts(vec2 metres, vec2 spacing) {
	float across=urban_joint(metres.x+.16,spacing.x,.0080);
	float along=urban_joint(metres.y+.73,spacing.y,.0100);
	float round_across=urban_joint(metres.x+.166,spacing.x,.022)*.31;
	float round_along=urban_joint(metres.y+.736,spacing.y,.025)*.31;
	return vec2(max(across,along),max(round_across,round_along));
}

float urban_stamp(vec2 cell) {
	// Deterministic hue/cure variation between actual adjacent concrete pours.
	return fract(sin(dot(mod(cell,4096.0),vec2(1.618,2.733)))*3952.77)-.5;
}
