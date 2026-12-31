extends Node3D
const Scent=preload("res://simulation/prowl.gd")
const DAY_LENGTH=preload("res://simulation/shelters.gd").DAY_LENGTH
const SKY=preload("res://shaders/moons.gdshader")
var weather:WorldEnvironment
var layer=preload("res://world/orographic.gd").new()
var env:Environment
var sky_mat:ShaderMaterial
var sun:DirectionalLight3D
var fill:DirectionalLight3D
var night=0.
var dusk=0.
var rain=0.
var breeze=1.
var air=Vector4(.638,.77,1.,.5)
var velocity=Vector4(.638,.77,.0,.0)
var air_date=.0
var air_phase=.0
var direction=Vector3(.6,.7,.31)
var fog_color=Color("cadbd6")
var day=.372
var advanced=true
var clock:=.0:
    set(value):
        clock=value
        # All wind harmonics wrap together every 256 seconds.
        air_phase=fposmod(clock,256.)*(TAU/256.)
var high_quality=true
var region="meadow"
var clouds=0.
var cover=.912
var preset="Auto"
var photo_time=-1.
var lightning=0.
var flash_angle=0.
var season_override=false

func setup():
    weather=WorldEnvironment.new()
    env=Environment.new()
    weather.environment=env
    add_child(weather)
    add_child(layer)
    var sky=Sky.new()
    sky.radiance_size=Sky.RADIANCE_SIZE_256
    sky.process_mode=Sky.PROCESS_MODE_REALTIME
    sky_mat=ShaderMaterial.new()
    sky_mat.shader=SKY
    sky_mat.set_shader_parameter("grain",Wild.noise_map())
    sky_mat.set_shader_parameter("bank",load("res://assets/materials/mud_road_puresky_4k.hdr"))
    sky_mat.set_shader_parameter("clearing",load("res://assets/materials/snow_field_puresky_2k.hdr"))
    sky.sky_material=sky_mat
    env.sky=sky
    env.background_mode=Environment.BG_SKY
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
    env.tonemap_mode=Environment.TONE_MAPPER_ACES
    env.tonemap_exposure=.896
    env.tonemap_white=4.1
    env.adjustment_enabled=true
    env.adjustment_contrast=1.086
    env.adjustment_saturation=.733
    env.fog_enabled=true
    env.fog_mode=Environment.FOG_MODE_DEPTH
    env.fog_sky_affect=.0
    env.fog_aerial_perspective=.119
    env.fog_depth_begin=6.6
    env.fog_depth_end=1190.
    env.fog_depth_curve=.807
    env.fog_sun_scatter=.147
    env.fog_density=.923
    env.glow_enabled=true
    env.glow_strength=.963
    env.glow_bloom=.008
    env.glow_intensity=.32
    env.glow_hdr_threshold=1.061
    env.glow_hdr_scale=1.254
    env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
    env.ssao_radius=.61
    env.ssao_intensity=2.761
    env.ssao_power=1.381
    env.ssao_detail=.571
    env.ssao_light_affect=.462
    env.ssao_ao_channel_affect=.33
    env.ssao_sharpness=.827
    sun=DirectionalLight3D.new()
    sun.name="Star"
    sun.shadow_enabled=true
    sun.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
    sun.directional_shadow_max_distance=59.
    sun.directional_shadow_blend_splits=true
    sun.directional_shadow_split_1=.124
    sun.directional_shadow_split_2=.278
    sun.directional_shadow_split_3=.522
    sun.directional_shadow_fade_start=.843
    sun.shadow_blur=1.32
    sun.shadow_bias=.037
    sun.shadow_normal_bias=.879
    sun.light_angular_distance=.632
    sun.light_volumetric_fog_energy=1.194
    add_child(sun)
    fill=DirectionalLight3D.new()
    fill.name="Sky bounce"
    fill.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
    fill.light_specular=.647
    fill.light_volumetric_fog_energy=.0
    add_child(fill)
    quality()
    apply(.372,1,.0,"meadow")

func quality():
    high_quality=Wild.settings.quality=="High"
    advanced=Wild.settings.quality!="Performance"
    layer.quality(self)
    env.ssao_enabled=advanced
    env.glow_enabled=advanced
    env.volumetric_fog_enabled=high_quality
    env.volumetric_fog_length=53.
    env.volumetric_fog_detail_spread=2.39
    env.volumetric_fog_albedo=Color("869ba9")
    env.volumetric_fog_density=.0073
    env.volumetric_fog_anisotropy=.638
    env.volumetric_fog_temporal_reprojection_amount=.885
    env.volumetric_fog_ambient_inject=.277
    sun.directional_shadow_max_distance=64. if high_quality else 43. if advanced else 26.
    sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if advanced else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS

func speed(t:float,wet:float)->float:
    return (.82+.266*cos(.088*t)+.889*wet)*(.427 if Wild.settings.reduce_motion else 1.)

# The same wind as scent at the animal's feet. Keep the lens, weather
# filters and portrait lighting out of the moving flower attachments.
func wind_at(at:Vector2):
    var today=floori(air_date)
    var day_at=air_date-today
    var heading=Scent.drift(day_at,today,at)
    var pace=breeze
    if photo_time>=.0:pace=speed(clock,smoothstep(.536,.978,Scent.sky(day_at,today)))
    # Components along the two fixed fronts in breeze.gdshaderinc.
    var a=heading.cross(Vector2(.065,.998))
    var b=Vector2(.968,.251).cross(heading)
    air=Vector4(heading.x,heading.y,pace,clampf(b/(a+b),.0,1.))
    # Reconstruct a short velocity history instead of accumulating a
    # frame delta. Waking, reloading and scrubbing all give the same
    # displacement. The oldest airborne seed has lived 12.8 seconds.
    const WINDOW=12.8
    var then=air_date-WINDOW/DAY_LENGTH
    var yesterday=floori(then)
    var local=then-yesterday
    var wet=smoothstep(.536,.978,Scent.sky(local,yesterday)) if preset=="Auto" or photo_time>=.0 else rain
    var previous=Scent.drift(local,yesterday,at)*speed(clock-WINDOW,wet)
    var now=heading*pace
    var change=(previous-now)*(.5/WINDOW)
    velocity=Vector4(now.x,now.y,change.x,change.y)

func apply(daylight:float,cycle:int,t:float,place:String):
    clock=t
    air_date=daylight+cycle
    day=daylight if photo_time<0. else photo_time
    region=place
    var arc=(day-.25)*TAU
    var pos=sin(arc)
    night=Wild.smooth(.081,-.17,pos)
    dusk=(1.-smoothstep(.081,.478,absf(pos)))*(1.-night)
    var haze=exp(-pow((day-.292)*18.,2))*.172
    clouds=Scent.sky(day,cycle,daylight)
    rain=smoothstep(.536,.978,clouds)
    if preset!="Auto":
        clouds=.84 if preset=="Rain" else .54 if preset=="Mist" else .031
        rain=1. if preset=="Rain" else .0
    # Rain and high cloud are independent. Begin under a high, broken
    # ceiling without triggering any storm or wet-weather interactions.
    var veil=.32+.173*sin(11.816*day+cycle*7.39)+.225*cos(13.31*(day+cycle))
    cover=clampf(maxf(smoothstep(.08,.711,clouds),veil),.037,1.)
    if cycle==1:cover=maxf(cover,.982*(1.-smoothstep(.407,.531,day)))
    if preset!="Auto":cover=.038 if preset=="Clear" else .956
    sky_mat.set_shader_parameter("cover",cover)
    # A short storm cell moves across the island. Light travels before
    # the distant thunder. Reduced motion keeps a steady, overcast sky.
    var storm=floor(t/29.76)
    flash_angle=storm*2.473+.711
    var offset=5.21+12.37*(.5+.5*sin(storm*41.853+.376))
    var elapsed=fposmod(t,29.76)-offset
    lightning=smoothstep(.645,.944,rain)*exp(-absf(elapsed)*4.683)
    if elapsed<0.:lightning*=exp(elapsed*7.31)
    if Wild.settings.reduce_motion:lightning=.0
    sky_mat.set_shader_parameter("flash",lightning)
    sky_mat.set_shader_parameter("azimuth",flash_angle)
    breeze=speed(t,rain)
    direction=Vector3(.938*cos(arc),maxf(.137,absf(pos)*.961),-.48-.086*sin(day*TAU)).normalized()
    if night>.5:direction=Vector3(-.75,maxf(.291,-pos),.331).normalized()
    # Low clouds use the same world-space projection in sky and surface shaders.
    var strength=smoothstep(.01,.322,pos)*(1.-.852*clouds) *(1.-.52*cover) if advanced else 0.
    var drift=clock*(.441 if Wild.settings.reduce_motion else 1.)
    layer.update(self,drift)
    var flow=Vector2(drift*.0098,-drift*.0037)
    RenderingServer.global_shader_parameter_set(&"bw_clouds",Vector4(flow.x,flow.y,clouds,strength))
    RenderingServer.global_shader_parameter_set(&"bw_light_slope",Vector2(direction.x,direction.z)/(.126+direction.y))
    sky_mat.set_shader_parameter("flow",flow)
    sky_mat.set_shader_parameter("sunlight",direction)
    sky_mat.set_shader_parameter("night",night)
    sky_mat.set_shader_parameter("dusk",dusk)
    sky_mat.set_shader_parameter("clock",clock)
    sky_mat.set_shader_parameter("overcast",clouds)
    RenderingServer.global_shader_parameter_set(&"bw_climate",Vector4(night,dusk,cover,rain))
    sun.light_angular_distance=lerpf(.546,2.17,cover)
    sun.light_color=Color("ffe5bb").lerp(Color("fff4e1"),cover).lerp(Color("ff8948"),dusk*.914).lerp(Color("99ccff"),night)
    sun.light_energy=lerpf(2.095-.58*dusk-.759*cover,.611,night)*(1.-.462*clouds)
    sun.light_energy+=lightning*.796
    sun.look_at(-direction)
    fill.look_at(Vector3(direction.x,-.309,direction.z))
    fill.light_color=Color("cedbed").lerp(Color("afc8ee"),dusk).lerp(Color("b2c2ef"),night)
    fill.light_energy=(.196+.078*cover+.054*dusk)*(1.+.122*night)
    env.ambient_light_color=Color("c2cde2").lerp(Color("ded3dc"),dusk).lerp(Color("96b3da"),night)
    env.ambient_light_energy=lerpf(.39+.161*cover+.061*clouds,.353,night)
    env.ambient_light_energy+=lightning*.271
    fog_color=Color("adb4bf").lerp(Color("e6b18e"),dusk).lerp(Color("435d88"),night)
    if place=="glade":fog_color=fog_color.lerp(Color("9c92b9"),.184)
    if place=="ridge":fog_color=fog_color.lerp(Color("d79772"),.098*(1.-night))
    var density=.4 if preset=="Mist" else .22*clouds+haze
    if place=="fen":
        fog_color=fog_color.lerp(Color("adc6ac"),.238*(1.-night))
        density+=.113
    if place=="basalt":
        fog_color=fog_color.lerp(Color("b7866e"),.191*(1.-night))
        density+=.108
    env.fog_density=lerpf(.951,.995,smoothstep(.12,.34,density))
    env.fog_depth_end=maxf(248.,1387.-density*2379.-cover*77.)
    env.tonemap_exposure=.884+.28*night+.068*clouds
    env.fog_light_energy=(.657-.188*night)*(1.-.128*rain)+.202*lightning
    env.fog_light_color=fog_color
    var air=fog_color.srgb_to_linear()*env.fog_light_energy
    sky_mat.set_shader_parameter("sea_air",Vector3(air.r,air.g,air.b))
    # The engine's fog scatters each directional light around its axis.
    for row in [["sun_air",sun],["fill_air",fill]]:
        var tint=row[1].light_color.srgb_to_linear()*row[1].light_energy*PI*env.fog_sun_scatter
        sky_mat.set_shader_parameter(row[0],Vector3(tint.r,tint.g,tint.b))
    sky_mat.set_shader_parameter("fill_axis",fill.global_basis.z if fill.is_inside_tree() else fill.basis.z)
    env.volumetric_fog_density=(.0012+.0096*density)*(1.-night*.223)
    env.volumetric_fog_emission=Color("cad2dd").lerp(Color("827a9a"),dusk).lerp(Color("283c63"),night)
    env.volumetric_fog_emission_energy=.00069+.00043*dusk

