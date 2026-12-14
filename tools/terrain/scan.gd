extends RefCounted
func stats(lab):
	var rows=[]
	for version in ["atlas","fold-1"]:
		for seed_id in [74,142,614,1,2,3,4,5,6,7]:
			var f=lab.field({"seed":seed_id,"version":version})
			for window in [[88,-329,2],[59000,54000,2000],[-99999988,-99999329,12000]]:
				var heights=[]
				var slopes=[]
				var good={}
				var forms={}
				var d=window[2]
				var start=Time.get_ticks_usec()
				for j in range(-16,17):
					for i in range(-16,17):
						var x=window[0]+d*i
						var z=window[1]+d*j
						var y=f.height(x,z)
						heights.append(y)
						var slope=lab.measure.grade(f,x,z)
						slopes.append(slope)
						if slope<=5:good[Vector2i(i,j)]=true
						if version=="fold-1":
							var r={}
							assert(f.evaluate(x,z,r)==y)
							forms[r.form]=forms.get(r.form,0)+1
				var elapsed=Time.get_ticks_usec()-start
				slopes.sort()
				heights.sort()
				rows.append({"seed":seed_id,"version":version,"window":window,"count":1089,"height_p05_50_95_max":[heights[54],heights[544],heights[1034],heights[-1]],"relief":heights[-1]-heights[0],"slope_p05_50_95":[slopes[54],slopes[544],slopes[1034]],"gentle_count":good.size(),"connected_samples":lab.measure.largest(good),"forms":forms,"us":elapsed})
			if version=="fold-1":
				var a=f.owner(0,0)
				for q in [15500,3200,0]:
					var x=a.x-(f.center(a,0)+q)*a.s
					var z=a.z+(f.center(a,0)+q)*a.c
					var sites=[]
					for w in [5,10,30]:sites.append(lab.measure.site(f,x,z,w))
					lab.save_json("site-%d-%d"%[seed_id,q],{"x":x,"z":z,"height":f.height(x,z),"sites":sites})
	lab.save_json("windows",rows)
	print("SCAN ",rows.size()," windows")

# Compare parallel approaches across the same fault and around its end.
func routes(lab):
	var f=lab.fold.new(74)
	var a=f.owner(0,0)
	var routes=[]
	for t in [13500.,4500.]:
		var points=[]
		for q in [-2300.,-1300.]:
			var offset=f.center(a,t)+q
			points.append([a.x+a.c*t-a.s*offset,a.z+a.s*t+a.c*offset])
		var section=lab.measure.profile(f,points[0],points[1])
		routes.append(section)
		print("SCAN fault crossing ",points," max degrees ",section.steep," ascent ",section.up)
	assert(routes[0].steep>60 and routes[1].steep<routes[0].steep)
	lab.save_json("crossings",routes)
