extends "res://src/arena.gd"
## Tiny, non-interactive diagrams on draft cards. Everything uses local coordinates
## inside the scope, so hovering a choice can never fire a live round.

func trace_line(start: Vector2, end: Vector2, tint: Color, pulse: float, width:=1.2) -> void:
	draw_line(start,end,Color(tint,.11+.16*pulse),width*3.6,true)
	draw_line(start,end,Color(tint,.6+.4*pulse),width,true)
	if pulse>.2: draw_line(start,end,Color(PAPER,pulse),maxf(.65,width*.35),true)
	image("halo",end,9.+7.*pulse,Color(tint,.6))
	draw_circle(end,1.7,PAPER)

func probe(pos: Vector2, tint: Color) -> void:
	image("halo",pos,18.,Color(tint,.45))
	draw_circle(pos,6.5,INK)
	ring(pos,6.,tint,1.2)
	draw_circle(pos,2.6,tint)
	draw_line(pos+Vector2(6,0),pos+Vector2(11,0),PAPER,2.1,true)

func target(pos: Vector2, fade:=1.) -> void:
	image("halo",pos,14.,Color(RED,.63*fade))
	image("shell",pos,8.2,Color(PAPER,fade))

func shockwave(pos: Vector2, tint: Color, f: float) -> void:
	var radius:=5.+f*23.
	draw_circle(pos,radius,Color(tint,.15*(1.-f)))
	ring(pos,radius,Color(tint,1.-f),1.7)
	ring(pos,radius*.69,Color(tint,(1.-f)*.65),1.)
	for i in 8:
		var v:=Vector2.from_angle(i*TAU/8.+.3)
		draw_line(pos+v*(radius-3.),pos+v*(radius+4.),Color(tint,1.-f),1.3,true)

func scope(at: Vector2, key: String, tint: Color, active: bool) -> void:
	draw_set_transform(at)
	box(-93,-36,186,72,Color("080e15"))
	for i in range(-6,7): box(i*14.,-35.,.6,70.,Color(tint,.11))
	for i in range(-2,3): box(-92.,14.*i,184.,.6,Color(tint,.11))
	for i in [-1,1]:
		for j in [-1,1]:
			var p:=Vector2(i*92,j*35)
			draw_line(p,p-Vector2(i*7,0),Color(tint,.76),1.)
			draw_line(p,p-Vector2(0,j*6),Color(tint,.76),1.)
	var tick:=.56 if rig.simple else fposmod(now*.5,1.)
	var phase:=fposmod(tick*2.,1.)
	var pulse:=.5+.5*cos(phase*TAU)
	var left:=Vector2(-69,0)
	var right:=Vector2(74,0)
	var middle:=Vector2.ZERO
	var dash:=smoothstep(.23,.79,tick)
	var player:=left.lerp(right,dash)
	var spark:=clampf((tick-.49)*2.6,0.,1.)
	var burst:=.5+.5*sin(tick*TAU)
	if active:
		box(-90.+180.*tick,-34,1.1,68,Color(tint,.25))
		image("halo",middle,38.,Color(tint,.13))
	match key:
		"auto":
			for i in 6:
				var y: float=(i-2.5)*9.5
				var f:=fposmod(phase-i/6.,1.)
				var tip:=Vector2(67.-absf(y)*.26,y)
				trace_line(left,tip,tint,exp(-f*6.))
				draw_circle(left.lerp(tip,smoothstep(0.,.52,f)),1.6,PAPER)
			probe(left,tint)
		"heavy":
			var energy:=exp(-phase*5.)
			trace_line(left,right,tint,energy,5.+4.*energy)
			for i in [-1.,1.]:
				var side:=Vector2(0,i*(10.+4.*energy))
				draw_line(left+side,right+side,Color(tint,.46),.9,true)
			for i in 5:
				var x:=fposmod(i*.2+phase,1.)*126.-59.
				draw_line(Vector2(x-2,-3),Vector2(x+1,0),PAPER,1.3,true)
				draw_line(Vector2(x-2,3),Vector2(x+1,0),PAPER,1.3,true)
			probe(left,tint)
		"magnet":
			var base:=Vector2(-63,13)
			var moved:=Vector2(player.x,-8.)
			if tick<.56: trace_line(base,Vector2(69,13),BLUE,pulse)
			else:
				var f:=smoothstep(.56,.8,tick)
				trace_line(base.lerp(moved,f),Vector2(69,13).lerp(moved,f),BLUE,1.-f)
			ring(moved,22.,Color(tint,.76),1.35)
			draw_circle(moved,22.,Color(tint,.12))
			probe(moved,tint)
		"stride","cut":
			for i in 3:
				var y: float=(i-1)*6.
				draw_line(Vector2(-75,y),player+Vector2(-7,y),Color(tint,.63),1.4,true)
			for i in 4:
				var x: float=i*30-45
				if key=="cut":
					var fade:=1.-smoothstep(x-7,x+9,player.x)
					if fade>0.: target(Vector2(x,0),fade)
					if absf(x-player.x)<30.: shockwave(Vector2(x,0),RED,clampf((player.x-x)/30.,0.,1.))
				else:
					var p:=Vector2(x,0)
					draw_polyline(PackedVector2Array([p+Vector2(-6,-11),p+Vector2(4,0),p+Vector2(-6,11)]),Color(tint,.48),2.4,true)
			probe(player,tint)
		"armor":
			for i in 7:
				var x:=float(i-3)*21.
				var lit:=i<2 or tick>(i-2)*.12+.12
				var c:=tint if i<5 else PAPER
				draw_rect(Rect2(x-8.,-13.,16.,26.),Color(c,.76 if lit else .24),false,1.15)
				if lit:
					box(x-5,-10,10,20,c)
					image("halo",Vector2(x,0),20.,Color(tint,.36))
				if i>=5:
					var col:=INK if lit else tint
					box(x-3,-1,6,2,col)
					box(x-1,-3,2,6,col)
		"double":
			for i in 16:
				var x: float=i*9.4-70.5
				var height:=14. if i%8==0 else (8. if i%4==0 else 4.)
				box(x-2.,-height,4.,height*2.,tint if i%8==0 else Color(tint,.4))
			var needle:=Vector2(tick*150.-70.5,0)
			draw_line(needle-Vector2(0.,23.),needle+Vector2(0.,23.),PAPER,1.6,true)
			star(needle,9.+15.*pulse,tint,exp(-phase*5.))
		"nova","drop":
			if key=="nova" and tick<.5: trace_line(Vector2(0,-26),Vector2(0,26),BLUE,pulse)
			var q:=player if key=="nova" else middle
			if key=="drop": trace_line(middle,right,tint,exp(-phase*5.))
			for i in 4:
				var axis:=Vector2.from_angle(i*PI*.5+.52)
				var f:=phase if key=="drop" else spark
				var dist:=22.+smoothstep(.2,.7,f)*11.
				target(middle+axis*dist,1.-smoothstep(.35,.86,f))
			if key=="drop" or tick>.49: shockwave(middle,tint,phase if key=="drop" else spark)
			probe(q,tint)
		"cross":
			trace_line(left+Vector2(0,24),right-Vector2(0,24),tint,pulse)
			trace_line(left-Vector2(0,24),right+Vector2(0,24),BLUE,1.-pulse)
			shockwave(middle,tint,phase)
			star(middle,17.,tint,pulse)
		"gravity":
			trace_line(left,right,tint,pulse)
			for i in 5:
				var f:=fposmod(tick+i*.12,1.)
				var side:=1. if i%2 else -1.
				var x:=i*25.-50.
				var y:=side*(26.-26.*smoothstep(.18,.94,f))
				draw_line(Vector2(x,side*26.),Vector2(x,y),Color(tint,.52),1.,true)
				target(Vector2(x,y))
		"spread":
			for i in [-1,0,1]:
				trace_line(left,right+Vector2(0,i*24.),tint,pulse,2.1 if i==0 else 1.)
			probe(left,tint)
		"arc":
			var points:=[Vector2(-27,0),Vector2(8,-20),Vector2(32,17),Vector2(69,-6)]
			var last:=left
			for i in points.size():
				var q: Vector2=points[i]
				var path:=PackedVector2Array([last])
				for j in range(1,6):
					path.append(last.lerp(q,j/6.)+Vector2(0,sin(j*64.+tick*TAU*4.)*4.))
				path.append(q)
				draw_polyline(path,tint,1.7,true)
				target(q)
				if int(phase*4)==i: star(q,16.,tint,.86)
				last=q
			probe(left,tint)
	draw_set_transform(Vector2.ZERO)
