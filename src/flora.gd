extends RefCounted
var rng=RandomNumberGenerator.new()
var st:SurfaceTool
var wood:SurfaceTool
var masks={}

func randv():
 return Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))

func radial(a):
 return Vector3(cos(a),0,sin(a))

func leaf(p,n,c,w,uv=Vector2.ZERO):
 st.set_normal(n)
 st.set_uv(uv)
 st.set_color(Color(c.r,c.g,c.b,w))
 st.add_vertex(p)

func twig(a,b,r,r2):
 var n=(b-a).normalized()
 var tangent=n.cross(Vector3.FORWARD).normalized()
 var seg=8 if r>.12 else 4
 for i in seg:
  for id in [0,1,2,2,1,3]:
   var u=(i+id%2)/float(seg)
   var dir=tangent.rotated(n,u*TAU)
   var p=(a+dir*r) if id<2 else (b+dir*r2)
   wood.set_uv(Vector2(u,p.y*.5))
   wood.set_normal(dir)
   wood.add_vertex(p)

# A branch mask, drawn once at load. Supersampling keeps small leaves visible in the mip chain.
func sprig(im,a,b,width,shade):
 var axis=(b-a).normalized()
 var span=a.distance_to(b)
 var across=Vector2(-axis.y,axis.x)
 for j in range(ceili(span)):
  var f=j/span
  var p=a.lerp(b,f)
  var rad=width*pow(maxf(0.,sin(PI*f)),.64)
  for k in range(-ceili(rad),ceili(rad)+1):
   var xy=Vector2i(p+across*k)
   if xy.x<0 or xy.y<0 or xy.x>=256 or xy.y>=256:continue
   var intensity=shade*(.88+(.14 if k>0 else 0.0))
   im.set_pixelv(xy,Color(intensity,intensity,intensity,1.))

func branch_mask(pine):
 if masks.has(pine):return masks[pine]
 var im=Image.create(256,256,false,Image.FORMAT_RGBA8)
 var a=Vector2(126,249)
 var b=Vector2(128,12)
 sprig(im,a,b,2.9,.54)
 for i in 13:
  var p=a.lerp(b,(i+.72)/14.)
  var side=1 if i%2==0 else -1
  var size=sqrt(1.-i/14.)*rng.randf_range(.7,1.)
  var q=p+Vector2(side*99.,-63.)*size
  sprig(im,p,q,1.72,.61)
  var count=19 if pine else 7
  for j in count:
   var t=p.lerp(q,(j+.7)/count)
   var n=(-1 if j%2==0 else 1)
   var direction=(q-p).normalized().rotated(n*rng.randf_range(.31,1.32))
   var to=t+direction*rng.randf_range(28.,49.)*(.51+size*.49)
   sprig(im,t,to,1.9 if pine else rng.randf_range(5.2,9.8),rng.randf_range(.59,1.))
 im.fix_alpha_edges()
 im.generate_mipmaps()
 masks[pine]=ImageTexture.create_from_image(im)
 return masks[pine]

func crown(p,size,shade,pine):
 for i in (14 if pine else 35):
  var d=randv().normalized()
  var f=rng.randf()
  var pt=p+d*Vector3(1,.63,1)*size*sqrt(f)*(.67 if pine else .83)
  var u=radial(rng.randf()*TAU)*rng.randf_range(.26,.42)*size
  var v=randv().normalized()*size*.34
  v.y+=size*(.13 if not pine else -.32)
  v+=d*.22*size
  if pine:
   pt.y-=size*.18
  var n=(Vector3.UP*.96+d*.74+randv()*.38).normalized()
  var co=shade*rng.randf_range(.66,1.24)*clamp(.82+f*.24+d.y*.39,.29,1.35)
  leaf(pt-u-v,n,co*.66,.12,Vector2(0,1))
  leaf(pt-u+v,n,co,1,Vector2(0,0))
  leaf(pt+u+v,n,co,1,Vector2(1,0))
  leaf(pt-u-v,n,co*.66,.12,Vector2(0,1))
  leaf(pt+u+v,n,co,1,Vector2(1,0))
  leaf(pt+u-v,n,co*.66,.12,Vector2(1,1))

func setup():
 st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var m=ShaderMaterial.new()
 m.shader=preload("res://src/foliage.gdshader")
 st.set_material(m)
 return m

func tree(id):
 rng.seed=306+id
 var pine=id==2
 var m=setup()
 m.set_shader_parameter("trees",true)
 m.set_shader_parameter("branch",branch_mask(pine))
 wood=SurfaceTool.new()
 wood.begin(Mesh.PRIMITIVE_TRIANGLES)
 var bark=StandardMaterial3D.new()
 bark.albedo_texture=load("res://art/land/bark.jpg")
 bark.albedo_color=Color(.82,.81,.78)
 bark.cull_mode=BaseMaterial3D.CULL_DISABLED
 wood.set_material(bark)
 var start=Vector3(0,-.4,0)
 var shade=[Color(.053,.18,.028),Color(.174,.261,.041),Color(.055,.135,.048)][id]
 for i in 10:
  var end=start+Vector3.UP*(1.16 if pine else .8)+randv()*(.085 if pine else .24)
  twig(start,end,.37-i*.035+(.16 if i==0 else 0.),.335-i*.035)
  if i==0:
   for j in 6:
    var off=radial(j*TAU/6)
    twig(off*.19+Vector3.UP*.63,off*1.2-Vector3.UP*.22,.18,.057)
  if i>=2:
   for j in (4 if pine else 2):
    var k=i*2.4+j*(TAU/4 if pine else PI)
    var way=radial(k)
    var f=(1.-i*.09) if pine else (1.-abs(i-5)*.10)
    var p=start.lerp(end,rng.randf())
    var mid=p+way*f*1.6+Vector3.UP*(.16 if pine else .8)
    twig(p,mid,f*.136,.062*f)
    for a in [-1,1]:
     var tip=mid+way.rotated(Vector3.UP,a*.53)*f*(1.25 if pine else 2.1)
     tip.y+=rng.randf_range(-.55,-.1) if pine else rng.randf_range(.2,1.5)
     twig(mid,tip,.079*f,.013)
     crown(tip.lerp(mid,.23),(.58+f*.88) if pine else (1.+f*.54),shade*(.72+i*.041),pine)
  start=end
 crown(start-Vector3.UP*.16,.73 if pine else 1.2,shade,pine)
 wood.index()
 var tree_mesh=wood.commit()
 st.index()
 st.commit(tree_mesh)
 return tree_mesh

func clutch(id):
 rng.seed=906+id
 setup()
 for i in (29 if id==0 else 6):
  var p=randv()*Vector3(.29,0,.29)
  var u=radial(rng.randf()*TAU)
  var width=u*(rng.randf_range(.006,.017) if id==0 else .006)
  var height=rng.randf_range(.18,.47) if id==0 else rng.randf_range(.35,.67)
  var bend=u.cross(Vector3.UP)*rng.randf_range(.02,.26)
  var mid=p+Vector3.UP*height*.62+bend*.27
  var top=p+Vector3.UP*height+bend
  var col=Color(.082,.233,.026)*rng.randf_range(.54,1.31)
  var n=(Vector3.UP+u.cross(Vector3.UP)*.73).normalized()
  var pts=[p-width,p+width,mid-width*.6,mid+width*.6,top]
  for a in [0,1,2,2,1,3,2,3,4]:
   var t=[.0,.0,.53,.53,1.0][a]
   leaf(pts[a],n,col*(.09+t),t)
  if id>0:
   var dye=[Color.WHITE,Color(.66,.082,.24),Color(.81,.80,.65),Color(.36,.16,.69)][id]*rng.randf_range(.67,1.04)
   var r=rng.randf_range(.039,.07)
   var center=top+Vector3.UP*r*.26
   var pitch=Basis(u,rng.randf_range(-.91,.91))
   var axis=pitch*Vector3.UP
   var count=5 if id==1 else 7
   var core=Color(.88,.45,.043)
   for j in count:
    var a=pitch*radial(j*TAU/count)*r
    var b=pitch*radial((j+1)*TAU/count)*r
    var outer=(a+b)*.5
    var spread=(a-b)*.36
    var e=top+outer*.86+axis*r*.39
    var tip=e+outer*.27+axis*r*rng.randf_range(.11,.35)
    var edge=[e+spread,tip+spread*.67,tip-spread*.67,e-spread]
    var face=(axis-outer.normalized()*.28).normalized()
    for k in 3:
     leaf(top,axis,dye*.29,1)
     leaf(edge[k],face,dye*(.82 if k==0 else 1.),1)
     leaf(edge[k+1],face,dye*(.82 if k==2 else 1.),1)
    leaf(center+axis*r*.1,axis,core,1)
    leaf(center+a*.26,axis,core*.68,1)
    leaf(center+b*.26,axis,core*.68,1)
 st.index()
 return st.commit()

