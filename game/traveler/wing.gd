extends Node3D
# Two hinged spars carry three overlapping fans. Rest axis +X, leading edge +Z.
var fan=[]
var elbow=Node3D.new()
var material=ShaderMaterial.new()
func vane(length:float,width:float,layer:int,index:int):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	for side in [1.,-1.]:
		for j in 21:
			var u=j/20.
			var w=width*pow(maxf(.00003,sin(pow(u,.79)*PI)),.56)
			for k in 9:
				var v=(k-4)*.25
				var c=Color("fff5cf").lerp(Color("a8c8bc"),.43*(1.-u)+.26*absf(v))
				if side<0:c=Color("05617a").lerp(Color("36c1b2"),u)
				if layer==2:c=Color("07556b").lerp(Color("0baa9c"),u)
				if u>.84+.07*v and layer!=2:c=Color("117689")
				if u>.931+.04*v or (k==4 and j<17) or (j==17 and layer==2):c=Color("ffcc61")
				if layer==0 and u>.74+v*.12 and u<.8+v*.12:c=Color("d3a85d")
				if k==0 or k==8:c=c.darkened(.23)
				st.set_color(c)
				st.set_normal(Vector3(.18*u,side,v*.42).normalized())
				st.add_vertex(Vector3(u*length,-u*u*.09*length+w*(.06*side+.19*(1.-absf(v)))-.018*v,w*v-.12*length*u*u))
		var start=189 if side<0 else 0
		for j in 20:
			for k in 8:
				for n in [0,1,9,9,1,10]:st.add_index(start+j*9+k+n)
	var m=MeshInstance3D.new()
	m.mesh=st.commit()
	(elbow if layer==0 else self).add_child(m)
	fan.append([m,layer,index])
func _ready():
	material.shader=preload("paint.gdshader")
	add_child(elbow)
	for j in 10:vane(1.67-.068*j+.065*sin(j*1.9)-.16*exp(-j*1.4),.157,0,j)
	for j in 12:vane(.23+.080*j+.039*sin(j*1.14),.15,1,j)
	for j in 14:vane(.14+.048*j,.112,2,j)
func bend(open,beat,lag,time,brake):
	var a=smoothstep(.0,.84,open)
	var b=smoothstep(.16,1.,open)
	scale=Vector3.ONE*lerpf(.66,1.18,b)
	rotation=Vector3(-.12-brake*.37,-.21*(1.-a)+.11*a,lerpf(-1.43,.33+beat*.61,a))
	elbow.position=Vector3(.83,.04,0)
	elbow.rotation=Vector3(0.,.17*b,lerpf(2.95,-.38+lag*.49,b))
	for f in fan:
		var m=f[0]
		var j=f[2]
		var primary=f[1]==0
		var u=j/(9. if primary else (11. if f[1]==1 else 13.))
		var t=smoothstep(.08*u,1.,open)
		var offset=.008*sin(time*4.+j*.77)+.018*lag
		if primary:
			m.position=Vector3(.021*j,.006*j,-.009*j)
			m.rotation=Vector3(.14+offset,lerpf(PI-.09-u*.17,.02+u*1.04,t),lerpf(-.03+u*.19,offset+.08*sin(u*PI)+u*.015,t))
		else:
			m.position=Vector3(.79*u,.045+f[1]*.043+.02*sin(u*PI),-.01)
			m.rotation=Vector3(.09+offset,lerpf(.1+u*.12,1.18-.18*u,t),-.08+offset)
		m.scale=Vector3(lerpf(.44 if primary else .29,1.,t),1.,lerpf(.61,1.,t))

var first_person=false
func perspective(first):
	first_person=first
	for f in fan:f[0].cast_shadow=3 if first else 1
