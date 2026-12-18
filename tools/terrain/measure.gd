extends RefCounted

static func grade(f,x,z,d=0.5):
	return rad_to_deg(atan(sqrt(pow(f.height(x+d,z)-f.height(x-d,z),2)+pow(f.height(x,z+d)-f.height(x,z-d),2))/(2*d)))

static func relief(f,x,z,r):
	var lo=INF
	var hi=-INF
	for i in range(-2,3):
		for j in range(-2,3):
			var h=f.height(x+i*r*.5,z+j*r*.5)
			lo=minf(lo,h)
			hi=maxf(hi,h)
	return hi-lo

static func largest(good):
	var best=0
	while good.size():
		var stack=[good.keys()[0]]
		var count=0
		while stack.size():
			var p=stack.pop_back()
			if good.erase(p):
				count+=1
				for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					if good.has(p+d):stack.append(p+d)
		best=maxi(best,count)
	return best

static func site(f,x,z,w):
	var n=int(2*w)
	var good={}
	var rows=[]
	var peak=0.
	var rough=0.
	var edge=false
	var lo=INF
	var hi=-INF
	for j in n+1:
		var row=[]
		for i in n+1:
			var h=f.height(x+(i-w)*.5,z+(j-w)*.5)
			lo=minf(lo,h)
			hi=maxf(hi,h)
			row.append(h)
			if i and j:
				var a=row[i-1]
				var b=rows[-1][i]
				var c=rows[-1][i-1]
				var g=rad_to_deg(atan(2*sqrt(maxf((h-a)**2+(h-b)**2,(c-a)**2+(c-b)**2))))
				peak=maxf(peak,g)
				if g<=5:good[Vector2i(i,j)]=true
				if g>12 and (i==1 or j==1 or i==n or j==n):edge=true
				rough=maxf(rough,absf(h+c-a-b))
		rows.append(row)
	return dict_site(w,peak,hi-lo,rough,largest(good)*.25,edge)

static func dict_site(w,peak,span,rough,area,edge):
	return {"width":w,"max_deg":peak,"span":span,"twist":rough,"gentle_m2":area,"steep_edge":edge}

static func profile(f,a,b):
	var length=sqrt((a[0]-b[0])**2+(a[1]-b[1])**2)
	var n=clampi(ceili(length/.5),1,1024)
	var step=length/n
	var h=[]
	var up=0.
	var down=0.
	var steep=0.
	for i in n+1:
		var y=f.height(lerpf(a[0],b[0],float(i)/n),lerpf(a[1],b[1],float(i)/n))
		if i:
			var dh=y-h[-1]
			up+=maxf(0,dh)
			down+=maxf(0,-dh)
			steep=maxf(steep,rad_to_deg(atan2(absf(dh),step)))
		h.append(y)
	return {"a":a,"b":b,"length":length,"step":step,"up":up,"down":down,"steep":steep,"h":h}
