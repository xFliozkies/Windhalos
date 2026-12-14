extends RefCounted
# The original garden. Coordinates in metres relative to the processional path.
var noise=FastNoiseLite.new()
var ridge=FastNoiseLite.new()
func _init():
	noise.seed=142
	noise.frequency=.037
	noise.fractal_octaves=4
	ridge.seed=87
	ridge.frequency=.0025
	ridge.fractal_type=FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves=6
func height(x:float,z:float)->float:
	var r=sqrt(x*x+z*z)
	var rough=noise.get_noise_2d(x,z)
	var shore=x+6.+sin(z*.16)*3.+z*.22
	var dz=z+23.
	var land=2.45+z*.09+rough*1.5+sin(x*.32+z*.1)*.7
	land+=maxf(0.,x-9.)*.24+maxf(0.,z-14.)*.14
	land-=4.4*(1.-smoothstep(-5.,3.,shore))*(1.-smoothstep(-2.,9.,z))
	land=lerpf(land,1.45,1.-smoothstep(5.8,10.,sqrt((x-6.)*(x-6.)+dz*dz*2.)))
	if r<38.:return land
	var backdrop= -7.+rough*6.+smoothstep(70.,295.,r)*(18.+88.*ridge.get_noise_2d(x+337,z+193)+rough*7.)
	return lerpf(land,backdrop,smoothstep(38.,74.,r))
func path(x:float,z:float)->float:
	return 1.-smoothstep(.3,1.66,absf(x-1.15-1.8*sin(z*.21)-maxf(0.,-z-7.)*.2)+noise.get_noise_2d(x*3.,z*3.)*.54)
func hue(_x:float,_z:float)->float:return 0.
func slope(x:float,z:float)->Vector3:
	return Vector3(height(x-.33,z)-height(x+.33,z),.66,height(x,z-.33)-height(x,z+.33)).normalized()

func garden(batch):
	for a in [[0,-6.8,2,1.1],[1,10,-4,1.1],[3,16,-14,.82],[2,-14,6,.83],[4,7,13,1.14],[2,5,18,1.],[0,-3,17,1.2],[3,-15,15,.88],[1,-9,12,1.],[4,13.28,6.3,.69],[0,16,-25,.88],[3,25,-34,1.2]]:
		batch.place("Trees",a[0],a[1],a[2],a[3],a[1]*1.87,0)
	batch.place("Relics",0,6.,-23.,1.,-.12,0)
	for a in [[1,3.65,2.,.98],[1,-1.,-5.,1.12],[2,9.,-14.,.93],[2,12.,-12.,.6],[1,1.5,-17,1.],[1,8,-18,1.]]:
		batch.place("Relics",a[0],a[1],a[2],a[3],-.2,0)
	for a in [[1,-3,4,.97],[5,4.93,.94,1.12],[3,-5,-3,1.76],[7,6,-7,1.7],[4,-2,-10,.86],[9,19,-9,2.7],[11,-24,-30,4.],[11,-29,-39,4.8],[8,-22,-38,3.6],[9,20,3,4.3]]:
		batch.place("Stone",a[0],a[1],a[2],a[3],a[2]*.52,0,INF,"cliff" if a[1]<-20 or a[1]==20 else "boulder")
