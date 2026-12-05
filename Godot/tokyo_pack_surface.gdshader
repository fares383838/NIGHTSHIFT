shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://nightshift_scene_lighting.gdshaderinc"
global uniform vec4 nightshift_sky_cycle;
global uniform vec3 nightshift_wangan_weather;
uniform sampler2D night_posters : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// RGBA data (not sRGB): signed tangent normal XY, roughness, mineral luminance.
// Six world-scale samples share one repeat-safe padded atlas; one lookup per skin.
uniform sampler2D envelope_nxnyrv : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D letters : filter_linear_mipmap, repeat_disable;
instance uniform float tokyo_pack_mobile = 0.0;
instance uniform float tokyo_pack_range = 1400.0;
varying flat vec2 kind;
varying vec3 envelope_sth; // projected local metres and height above the parcel

varying flat vec2 parcel_pattern;

void vertex() {
	kind = CUSTOM0.xy;
	vec3 axis = abs(NORMAL);
    vec2 st = axis.y > max(axis.x,axis.z) ? vec2(VERTEX.x,VERTEX.z*sign(NORMAL.y)) :
           (axis.x > axis.z ? vec2(-VERTEX.z*sign(NORMAL.x),-VERTEX.y) : vec2(VERTEX.x*sign(NORMAL.z),-VERTEX.y));
    envelope_sth = vec3(st,VERTEX.y);
	parcel_pattern = fract(floor(MODEL_MATRIX[3].xz*0.50)*vec2(.1233,.1511))*173.0;
}

float noise2(vec2 a) {
	vec3 b = fract(a.xyx*vec3(.1031,.1030,.0973));
	b += dot(b,b.yzx+33.33);
	return fract((b.x+b.y)*b.z);
}

// Signed UV gradients below orient metric window grids on bevels, curves and both
// sides of a mirrored street. Ray/box + one finite furniture plane; no ray march.
float stripe(float v, float width, float feather) {
    return 1.-smoothstep(width,width+feather,abs(v));
}
vec3 office(vec2 ray_xy, vec2 grid, vec3 ray, float room, vec3 warm, float retail) {
    vec3 origin = vec3(fract(grid),.0001);
    // Relative depth, width and height in metres keep cross-window motion plausible.
    vec3 dir = vec3(ray_xy.x*1.04,ray_xy.y*1.22,max(.07,-ray.z)*.73);
    vec3 inv = (step(vec3(0.),dir)*2.-1.)/max(abs(dir),vec3(.001));
    vec3 wall_t = (step(vec3(0.),dir)-origin)*inv;
    float t = min(wall_t.x,min(wall_t.y,wall_t.z));
    vec3 hit = clamp(origin+t*dir,0.,1.);
    float back = step(wall_t.z,min(wall_t.x,wall_t.y));
    float horiz = step(wall_t.y,min(wall_t.x,wall_t.z));
    float ceiling = horiz*(1.-step(.50,hit.y)); // grid Y runs down
    vec3 surface = warm * (.56 + .18*back - .27*horiz + .10*ceiling);
    float spot = 1.-smoothstep(.0,.92,length(vec2(hit.x-.54,(hit.y-.23)*.75)));
    surface += warm*(.12+.15*spot)*back;
    // Vertical rib behind desk and recessed luminous two-strip ceiling fixtures.
    float partition = stripe(hit.x-(.18+.53*room),.011,.010)*back;
    surface *= 1.-partition*.55;
    float lamps = max(stripe(hit.x-.25,.033,.026),stripe(hit.x-.73,.033,.026));
    surface+=warm*lamps*ceiling*smoothstep(.04,.18,hit.z)*(1.-smoothstep(.76,.92,hit.z))*1.45;
    surface+=warm*stripe(hit.y-.09,.019,.016)*back*.75;
    // Intersect a separate desk/monitor plane in front of back wall, allowing
    // real occlusion by nearer reveals and furniture parallax through corners.
    float ft=(.41+.22*room-origin.z)/dir.z;
    vec2 f=origin.xy+ft*dir.xy;
    float inner=step(ft,t)*step(0.,f.x)*step(f.x,1.)*step(0.,f.y)*step(f.y,1.);
    float desk=step(.12,f.x)*step(f.x,.88)*stripe(f.y-.72,.025,.014);
    float screen=step(abs(f.x-(.32+.31*room)),.11)*step(abs(f.y-.568),.066);
    float stand=stripe(f.x-(.32+.31*room),.012,.013)*step(.60,f.y)*step(f.y,.72);
    // Store shelves/counters sit behind the pane in the same room pass.
    float aisles=step(.16,f.x)*step(f.x,.86);
    float shelves=max(stripe(f.y-.57,.022,.015),stripe(f.y-.77,.028,.015))*aisles;
    float cartons=step(.53,fract(f.x*9.0+room))*step(.59,f.y)*step(f.y,.73)*aisles;
    desk=mix(desk,max(shelves,cartons*.56),retail);
    screen *= 1.0-retail; stand *= 1.0-retail;
    surface*=1.-inner*max(desk,max(screen,stand))*.78;
    surface += vec3(.12,.33,.41)*inner*screen*step(.40,room);
    return surface;
}


// Padded PBR atlas coordinates are wrapped in *each* cell. Explicit gradients of
// the unwrapped coordinate keep mip selection continuous across tile boundaries.
vec4 sample_skin(vec2 uv, vec2 dx, vec2 dy, float slot) {
    vec2 cell = vec2(mod(slot,4.),floor(slot*.25));
    vec2 scale = vec2(.25,.5);
    vec2 uv0 = (cell+.03125+fract(uv)*.9375)*scale;
    return textureGrad(envelope_nxnyrv,uv0,dx*scale*.9375,dy*scale*.9375);
}
// Rebuild basis from signed metric UVs, no tangent stream needed in the pooled meshes.
// A stable finite flat normal at UV poles or a subpixel projected surface.
mat3 surface_frame(vec3 n,vec3 px,vec3 py,vec2 ux,vec2 uy) {
    float det=ux.x*uy.y-ux.y*uy.x;
    vec3 t=(px*uy.y-py*ux.y)*sign(det);
    vec3 b=(py*ux.x-px*uy.x)*sign(det);
    t-=n*dot(n,t);
    b-=n*dot(n,b);
    return mat3(t*inversesqrt(max(dot(t,t),1e-14)), b*inversesqrt(max(dot(b,b),1e-14)),n);
}
void fragment() {
	// Evaluate all geometric derivatives BEFORE dither/discard, changing the normal
    // or choosing a room based on per-fragment data. Never take derivatives of fract().
    vec3 px=dFdx(VERTEX), py=dFdy(VERTEX);
    vec2 sx=dFdx(envelope_sth.xy), sy=dFdy(envelope_sth.xy);
    vec2 uvx=dFdx(UV), uvy=dFdy(UV);
    float range_m = length(VERTEX);
	float distance_fade = smoothstep(tokyo_pack_range*.80,tokyo_pack_range,range_m);
	if (distance_fade > .001) {
		float blue_noise = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		if (distance_fade > blue_noise) { discard; }
	}
	vec3 pigment = OUTPUT_IS_SRGB ? pow(max(COLOR.rgb,vec3(.0001)),vec3(.4545)) : COLOR.rgb;
	float mode = kind.x;
	float salt = kind.y;
	float night = decorative_lighting();
	float sun = nightshift_sky_cycle.x;
	float twilight = nightshift_sky_cycle.y;
	float rain = nightshift_wangan_weather.y;
	ALBEDO = pigment;
	ROUGHNESS = .67;
	METALLIC = .05;
	SPECULAR = .28;
	if (mode < .5) {
		// 0 existing cast concrete, .1 limestone, .2 brushed aluminium,
        // .3 powder-coated steel, .4 speckled granite. All use one surface.
        float slot=clamp(floor(mode*10.+.5),0.,4.);
        float alloy=1.-step(.25,abs(slot-2.));
        float coated=1.-step(.25,abs(slot-3.));
        float mineral=1.-max(alloy,coated);
        float tile_m=mix(1.35,1.9,1.-step(.25,abs(slot)));
        vec2 st=envelope_sth.xy/tile_m+parcel_pattern*.037;
        vec4 skin=sample_skin(st,sx/tile_m,sy/tile_m,slot);
        float grain=(skin.a-.54);
        float height0=max(0.,envelope_sth.z);
        // Capillary staining is concentrated in first 70 cm, not a dirt overlay
        // over every elevation. Porous stone absorbs more when wet than metal.
        float foot=(1.-smoothstep(.05,.81,height0))*mineral;
        float soil=foot*clamp(.65-grain*2.7,.1,1.);
        float wet=rain*(.23+foot*.42);
        vec3 patina=vec3(1.-.086*soil,1.-.094*soil,1.-.108*soil);
        ALBEDO=pigment*patina*(1.+grain*mix(.58,.85,mineral))*(1.-wet*.14*mineral);
        ROUGHNESS=clamp(skin.b-wet*(.16+.12*mineral),.14,.94);
        METALLIC=.80*alloy+.20*coated;
        SPECULAR=.34+.14*max(alloy,coated);
        mat3 basis=surface_frame(normalize(NORMAL),px,py,sx,sy);
        vec2 norm_xy=(skin.rg*2.-1.)*(.92-wet*.23);
        NORMAL=normalize(basis*vec3(norm_xy,sqrt(max(.02,1.-dot(norm_xy,norm_xy)))));
        // Retain a very low reflected city ambient only, never a self-lit wall.
        EMISSION=pigment*(.006+.008*sun);
    } else if (mode < 1.5) {
        float retail=step(1.10,mode);
		vec2 module_m=mix(vec2(2.24,2.95),vec2(3.00,3.58),salt);
        vec2 grid=UV/module_m;
        vec2 aa=clamp((abs(uvx)+abs(uvy))/module_m,vec2(.0001),vec2(1.));
        float sharp=1.-smoothstep(.11,.58,max(aa.x,aa.y));
        vec2 edge=abs(fract(grid)-.5);
        // Thin silicone joint over the *physical* framing and recessed windows.
        vec2 mask=1.-smoothstep(vec2(.477,.470)-aa*.48,vec2(.492)+aa*.48,edge);
        vec3 n=normalize(NORMAL),view=normalize(VIEW);
        float face=clamp(dot(n,view),.0,1.);
        float side=1.-smoothstep(.58,.93,abs(normalize(mat3(INV_VIEW_MATRIX)*n).y));
        float pane=mix(.88,mask.x*mask.y,sharp)*side;
        // IOR=1.52 (~4.26% normal-incidence reflection); dielectric GGX handles
        // probes / sky / road lamps. At grazing angles transmission falls away.
        float F=.0426+.9574*pow(1.-face,5.);
        float film_uv=2.6;
        vec4 film=sample_skin(envelope_sth.xy/film_uv+parcel_pattern*.029,sx/film_uv,sy/film_uv,5.);
        vec3 glass=vec3(.73,.88,.98); // steel blue
        if(salt>.25){glass=vec3(.83,.82,.84);} // neutral smoked
        if(salt>.50){glass=vec3(.96,.77,.62);} // bronze
        if(salt>.75){glass=vec3(.72,.93,.84);} // architectural green
        vec2 room_id=floor(grid)+vec2(73.3,36.8)*salt+parcel_pattern;
        float room=noise2(room_id);
        float floor_out=noise2(vec2(floor(grid.y),163.6*salt)+parcel_pattern);
        float office_type=noise2(vec2(floor(grid.x*.35),floor(grid.y)+1.2)+parcel_pattern.yx);
        // Some entire tenants are dark, while lit floors still have unused rooms.
        float occupied=smoothstep(.22+.35*floor_out,.33+.35*floor_out,room)*smoothstep(.12,.22,floor_out);
        float lit=mix(occupied*mix(.46,.79,room),mix(.38,.57,room),retail);
        vec3 office_tint=mix(vec3(.77,.85,.96),vec3(.98,.89,.76),office_type);
        office_tint=mix(office_tint,vec3(.99,.74,.50),smoothstep(.78,.97,office_type));
        office_tint=mix(office_tint,vec3(.98,.73,.48),retail*.85);
        vec3 interior=office_tint*.59;
        float blind_drop=noise2(room_id+vec2(29.6,88.1));
        blind_drop=step(.49,blind_drop)*(.16+.74*smoothstep(.49,.97,blind_drop))*(1.-retail*.84);
        vec2 inside=fract(grid);
        #if CURRENT_RENDERER != RENDERER_MOBILE
        if(tokyo_pack_mobile<.5 && sharp>.12 && range_m<410.){
            mat3 basis=surface_frame(n,px,py,uvx,uvy);
            vec2 ray=vec2(dot(-view,basis[0]),dot(-view,basis[1]));
            vec3 seen=office(ray,grid,vec3(0.,0.,-face),room,office_tint,retail);
            interior=mix(interior,seen,sharp*(1.-smoothstep(220.,410.,range_m)));
            // Blind slats are a thin separate plane inset 7 cm behind glazing.
            inside+=ray*.028/max(.15,face);
        }
        #endif
        float blinds=(1.-smoothstep(blind_drop-aa.y*.42,blind_drop+aa.y*.42,inside.y))*step(.02,blind_drop);
        float slat=.5+.5*cos((inside.y*20.+room*.12)*6.2831853);
        slat=mix(.5,slat,1.-smoothstep(.012,.049,aa.y));
        vec3 shutter=mix(vec3(.47,.49,.48),vec3(.72,.69,.60),office_type)*(.57+.30*slat);
        interior=mix(interior,shutter,blinds*sharp*.84);
        // Use the physical pane's tint; an unoccupied suite stays dim instead of
        // every window becoming the same emissive rectangle.
        float transmit=(1.-F)*pane;
        vec3 sheet=pigment*mix(vec3(1.),glass,.62);
        ALBEDO=mix(pigment*.53,sheet*(.66+.11*sun)+
                          interior*(.065+.085*sun)*(1.-F),pane);
        METALLIC=.025*pane;
        ROUGHNESS=mix(.54,clamp(film.b-.034*rain,.125,.255),pane);
        SPECULAR=mix(.24,.53,pane);
        float district_avg=.22;
        EMISSION=interior*mix(district_avg,lit,sharp)*transmit*night*(.98+.055*rain)
                 +sheet*.011*pane;
    } else if (mode < 4.5) {
		float power = night;
		if (mode>2.5 && mode<3.5) {
			float pulse = mod(TIME*.47+salt*.28,1.);
			power = max(.27,night)*(1.-smoothstep(.22,.38,pulse));
		} else if (mode>3.5) {
			power = max(.28,night);
		}
		ALBEDO = pigment*.47;
		ROUGHNESS = .38;
		EMISSION = pigment*power*mix(.55,1.75,salt)*(1.+rain*.24);
	} else if (mode < 5.5) {
		// Graphic-led emmissive advertising rather than a uniform magenta screen.
        // Cell borders inset half a gutter to keep mips from bleeding at seams.
        vec2 st = clamp(UV,vec2(0.),vec2(1.));
        float choice = min(3.,floor(salt*4.));
        vec2 cell = vec2(mod(choice,2.),floor(choice*.5));
        vec2 coord = (clamp(st,vec2(.005),vec2(.995))+cell)*.5;
        vec3 feed = texture(night_posters,coord).rgb;
        float filaments = .95+.05*cos(st.y*194.*6.28318);
        float pitch = 1.-smoothstep(.0008,.003,max(abs(uvx.y)+abs(uvy.y),abs(uvx.x)+abs(uvy.x)));
        float scan = .985+.015*cos((st.y*.71-TIME*.085)*6.28318);
        feed*=mix(1.,filaments,pitch)*scan;
        ALBEDO=feed*.40;
        ROUGHNESS=.28;
        SPECULAR=.33;
        EMISSION=feed*(.56+.86*night+.11*rain);
    } else {
		float glyph = texture(letters,UV2).r;
		if(glyph < .32){discard;}
		ALBEDO = pigment*.64;
		ROUGHNESS = .44;
		EMISSION = pigment*smoothstep(.32,.68,glyph)*(.07+1.70*night+.17*rain);
	}
}
